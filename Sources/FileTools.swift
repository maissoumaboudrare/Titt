import SwiftUI

final class FileJobs: ObservableObject {
  @Published private(set) var progress: VideoTransfer?
  @Published private(set) var busy = false
  @Published private(set) var message = ""
  private var downloadTask: URLSessionDownloadTask?
  private var processing: Task<Void, Never>?
  private var current: UUID?

  private func makeStage(_ token: UUID) throws -> URL {
    let base = FileManager.default.temporaryDirectory
    let stage = base.appendingPathComponent("Titt-video-" + token.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: false)
    return stage
  }

  private func save(_ source: URL) throws -> URL {
    let appSupport = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let directory = appSupport.appendingPathComponent("Titt/Vidéos", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(source.lastPathComponent)
    try FileManager.default.moveItem(at: source, to: url)
    return url
  }

  @discardableResult
  private func begin(_ description: String) -> UUID {
    let token = UUID()
    current = token
    busy = true
    message = description
    progress = nil
    return token
  }

  private func end(_ message: String) {
    current = nil
    busy = false
    progress = nil
    self.message = message
    downloadTask = nil
    processing = nil
  }

  @MainActor
  func download(_ raw: String, onSaved: @escaping (URL) -> Void) {
    guard !busy else { return }
    do {
      let link = try VideoLink(raw)
      let token = UUID()
      let stage = try makeStage(token)
      let job = begin("Téléchargement de la vidéo…")
      let transfer = VideoDownload(link: link, stage: stage) { [weak self] value in
        DispatchQueue.main.async {
          guard self?.current == job else { return }
          self?.progress = value
        }
      } complete: { [weak self] result in
        DispatchQueue.main.async {
          guard let self, self.current == job else {
            try? FileManager.default.removeItem(at: stage)
            return
          }
          self.downloadTask = nil
          self.processing = Task { [weak self] in
            defer { try? FileManager.default.removeItem(at: stage) }
            guard let self else { return }
            do {
              let staged = try result.get()
              self.message = "Vérification de la vidéo…"
              self.progress = nil
              _ = try await LocalVideo.load(staged)
              try Task.checkCancellation()
              guard self.current == job else { return }
              let saved = try self.save(staged)
              self.end("Vidéo ajoutée à la poche")
              onSaved(saved)
            } catch {
              if self.current == job { self.end(self.errorMessage(error)) }
            }
          }
        }
      }
      downloadTask = transfer.start()
    } catch { end(errorMessage(error)) }
  }

  @MainActor
  func trim(_ url: URL, video: LocalVideo, cut: VideoCut, onSaved: @escaping (URL) -> Void) {
    guard !busy else { return }
    let job = begin("Découpage de la vidéo…")
    processing = Task { [weak self] in
      guard let self else { return }
      do {
        let stage = try self.makeStage(job)
        defer { try? FileManager.default.removeItem(at: stage) }
        let dest = stage.appendingPathComponent(VideoLink.fileName(url, ext: "mp4", trimmed: true))
        try await video.export(cut, to: dest)
        try Task.checkCancellation()
        guard self.current == job else { return }
        let saved = try self.save(dest)
        self.end("Extrait ajouté à la poche")
        onSaved(saved)
      } catch {
        if self.current == job { self.end(self.errorMessage(error)) }
      }
    }
  }

  func clearMessage() { if !busy { message = "" } }
  @MainActor
  func cancel() {
    downloadTask?.cancel()
    processing?.cancel()
    end("Opération annulée")
  }

  private func errorMessage(_ error: Error) -> String {
    if let issue = error as? VideoFileError { return issue.localizedDescription }
    if let issue = error as? URLError {
      switch issue.code {
      case .cancelled: return "Opération annulée"
      case .appTransportSecurityRequiresSecureConnection:
        return "Ce serveur doit proposer un lien HTTPS."
      case .notConnectedToInternet, .networkConnectionLost, .timedOut:
        return "Connexion interrompue. Réessaie."
      default: return "Le téléchargement a échoué."
      }
    }
    return "La vidéo n’a pas pu être enregistrée ou traitée."
  }
}

struct VideoLinkEditor: View {
  let action: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @ViewState private var address = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Télécharger une vidéo").font(.headline)
      Text("Entre un lien direct vers un fichier MP4 ou MOV.").foregroundStyle(.secondary)
      TextField("https://", text: $address)
        .onSubmit(download)
      HStack {
        Spacer()
        Button("Annuler") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Télécharger", action: download)
          .keyboardShortcut(.defaultAction)
          .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.padding(18).frame(width: 420)
  }

  private func download() {
    guard !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    action(address)
    dismiss()
  }
}

struct VideoTrimEditor: View {
  let url: URL
  let action: (LocalVideo, VideoCut) -> Void
  @Environment(\.dismiss) private var dismiss
  @ViewState private var video: LocalVideo?
  @ViewState private var start = 0.0
  @ViewState private var end = 0.0
  @ViewState private var error = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Découper la vidéo").font(.headline)
      Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
      if let video {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 9) {
          GridRow {
            Text("Début (s)")
            TextField("Début", value: $start, format: .number)
          }
          GridRow {
            Text("Fin (s)")
            TextField("Fin", value: $end, format: .number)
          }
        }
        Text(
          "Durée totale · \(video.duration.formatted(.number.precision(.fractionLength(0...3)))) s"
        )
        .foregroundStyle(.secondary)
      } else if error.isEmpty {
        ProgressView("Lecture de la durée…")
      }
      if !error.isEmpty { Text(error).foregroundStyle(.orange) }
      HStack {
        Spacer()
        Button("Annuler") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Créer l’extrait", action: export)
          .keyboardShortcut(.defaultAction)
          .disabled(video == nil)
      }
    }.padding(18).frame(width: 375)
      .task {
        do {
          let loaded = try await LocalVideo.load(url)
          video = loaded
          end = loaded.duration
        } catch is CancellationError {
          return
        } catch {
          self.error = VideoFileError.media.localizedDescription
        }
      }
  }

  private func export() {
    guard let video else { return }
    do {
      let cut = try VideoCut(start: start, end: end, duration: video.duration)
      action(video, cut)
      dismiss()
    } catch { self.error = error.localizedDescription }
  }
}

struct VideoTransferStatus: View {
  @ObservedObject var jobs: FileJobs
  var body: some View {
    if !jobs.message.isEmpty {
      HStack {
        Text(jobs.message).lineLimit(1)
        if jobs.busy {
          if let transfer = jobs.progress {
            if let fraction = transfer.fraction {
              ProgressView(value: fraction).frame(maxWidth: 140)
              Text(fraction, format: .percent.precision(.fractionLength(0)))
            } else {
              Text(ByteCountFormatter.string(fromByteCount: transfer.received, countStyle: .file))
            }
          } else {
            ProgressView().controlSize(.small)
          }
          Button("Annuler") { jobs.cancel() }
        } else {
          icon("xmark", "Fermer") { jobs.clearMessage() }
        }
      }.font(.caption)
    }
  }
}
