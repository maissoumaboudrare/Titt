import AVFoundation

final class VideoDownload: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
  private let link: VideoLink
  private let stage: URL
  private let progress: (VideoTransfer) -> Void
  private let complete: (Result<URL, Error>) -> Void
  private var result: Result<URL, Error>?
  private var lastProgress = Date.distantPast
  private var checkedResponse = false

  init(
    link: VideoLink, stage: URL, progress: @escaping (VideoTransfer) -> Void,
    complete: @escaping (Result<URL, Error>) -> Void
  ) {
    self.link = link
    self.stage = stage
    self.progress = progress
    self.complete = complete
  }

  func start(configuration: URLSessionConfiguration? = nil) -> URLSessionDownloadTask {
    let config = configuration ?? .ephemeral
    config.httpShouldSetCookies = false
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.urlCache = nil
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.timeoutIntervalForRequest = 45
    let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    var request = URLRequest(url: link.url)
    request.setValue(
      "video/mp4, video/quicktime, video/x-m4v, application/octet-stream",
      forHTTPHeaderField: "Accept")
    let task = session.downloadTask(with: request)
    task.resume()
    return task
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    if let url = request.url, link.redirected(to: url, from: response.url) {
      completionHandler(request)
    } else {
      result = .failure(VideoFileError.redirect)
      completionHandler(nil)
      task.cancel()
    }
  }

  func urlSession(
    _ session: URLSession, downloadTask: URLSessionDownloadTask,
    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
  ) {
    if !checkedResponse, let response = downloadTask.response {
      checkedResponse = true
      do { _ = try link.fileExtension(response) } catch {
        result = .failure(error)
        downloadTask.cancel()
        return
      }
    }
    let now = Date()
    if now.timeIntervalSince(lastProgress) >= 0.12 {
      lastProgress = now
      progress(VideoTransfer(received: totalBytesWritten, expected: totalBytesExpectedToWrite))
    }
  }

  func urlSession(
    _ session: URLSession, downloadTask: URLSessionDownloadTask,
    didFinishDownloadingTo location: URL
  ) {
    guard result == nil else { return }
    result = Result {
      guard let response = downloadTask.response else { throw VideoFileError.response }
      let ext = try link.fileExtension(response)
      let handle = try FileHandle(forReadingFrom: location)
      defer { try? handle.close() }
      let header = try handle.read(upToCount: 8) ?? Data()
      guard VideoLink.hasMediaHeader(header) else { throw VideoFileError.type }
      let destination = stage.appendingPathComponent(
        VideoLink.fileName(response.url ?? link.url, ext: ext))
      try FileManager.default.moveItem(at: location, to: destination)
      return destination
    }
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    complete(result ?? .failure(error ?? VideoFileError.response))
    session.finishTasksAndInvalidate()
  }
}

struct LocalVideo {
  let asset: AVURLAsset
  let duration: Double

  static func load(_ url: URL) async throws -> Self {
    guard url.isFileURL else { throw VideoFileError.address }
    let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
    let (playable, protected, duration) = try await asset.load(
      .isPlayable, .hasProtectedContent, .duration)
    let tracks = try await asset.loadTracks(withMediaType: .video)
    guard playable, !protected, !tracks.isEmpty, duration.seconds.isFinite, duration.seconds > 0
    else { throw VideoFileError.media }
    return Self(asset: asset, duration: duration.seconds)
  }

  func export(_ cut: VideoCut, to destination: URL) async throws {
    guard
      let exporter = AVAssetExportSession(
        asset: asset, presetName: AVAssetExportPresetHighestQuality),
      exporter.supportedFileTypes.contains(.mp4)
    else { throw VideoFileError.export }
    exporter.timeRange = CMTimeRange(
      start: CMTime(seconds: cut.start, preferredTimescale: 60_000),
      end: CMTime(seconds: cut.end, preferredTimescale: 60_000))
    exporter.shouldOptimizeForNetworkUse = true
    try Task.checkCancellation()
    if #available(macOS 15, *) {
      try await exporter.export(to: destination, as: .mp4)
      return
    }
    exporter.outputURL = destination
    exporter.outputFileType = .mp4
    try await withTaskCancellationHandler {
      await exporter.export()
      if exporter.status == .completed { return }
      if exporter.status == .cancelled { throw CancellationError() }
      throw exporter.error ?? VideoFileError.export
    } onCancel: {
      exporter.cancelExport()
    }
  }
}

