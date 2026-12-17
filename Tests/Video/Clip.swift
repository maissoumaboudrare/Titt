import AVFoundation
import Foundation

@main
struct ClipTest {
  static func main() async throws {
    let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let source = dir.appendingPathComponent("source.mov")
    let target = dir.appendingPathComponent("extrait.mp4")
    let writer = try AVAssetWriter(outputURL: source, fileType: .mov)
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 128, AVVideoHeightKey: 96,
      ])
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: 128, kCVPixelBufferHeightKey as String: 96,
      ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? VideoFileError.export }
    writer.startSession(atSourceTime: .zero)
    let limit = Date().addingTimeInterval(10)
    for frame in 0..<48 {
      while !input.isReadyForMoreMediaData {
        guard Date() < limit else { throw VideoFileError.export }
        try await Task.sleep(nanoseconds: 5_000_000)
      }
      var buffer: CVPixelBuffer?
      guard let pool = adaptor.pixelBufferPool,
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer
      else { throw VideoFileError.export }
      CVPixelBufferLockBaseAddress(buffer, [])
      memset(
        CVPixelBufferGetBaseAddress(buffer), Int32(frame * 4),
        CVPixelBufferGetBytesPerRow(buffer) * 96)
      CVPixelBufferUnlockBaseAddress(buffer, [])
      guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(frame), timescale: 24))
      else { throw writer.error ?? VideoFileError.export }
    }
    input.markAsFinished()
    await writer.finishWriting()
    let clip = try await LocalVideo.load(source)
    let cut = try VideoCut(start: 0.25, end: 1.25, duration: clip.duration)
    try await clip.export(cut, to: target)
    let result = try await LocalVideo.load(target)
    precondition(abs(clip.duration - 2) < 0.06 && abs(result.duration - 1) < 0.06)
    let invalid = dir.appendingPathComponent("invalid.mp4")
    try Data("fakeftyp".utf8).write(to: invalid)
    let rejected = try? await LocalVideo.load(invalid)
    precondition(rejected == nil)
    print("AVFoundation · MOV de 2 s → extrait MP4 de 1 s et rejet du fichier invalide OK")
  }
}
