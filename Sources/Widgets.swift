import AVFoundation
import SwiftUI

struct Tray: View {
  @ObservedObject var m: Model
  @ViewState var feedback = ""
  @ViewState var downloads = false
  @ViewState var recent = [String]()
  func refresh() {
    let root = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    do {
      recent = try FileManager.default.contentsOfDirectory(
        at: root, includingPropertiesForKeys: [.contentModificationDateKey],
        options: .skipsHiddenFiles
      ).map {
        (
          $0,
          (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
            ?? Date.distantPast
        )
      }.sorted { $0.1 > $1.1 }.prefix(15).map { $0.0.path }
      feedback = ""
    } catch { feedback = error.localizedDescription }
  }
  var body: some View {
    VStack {
      HStack {
        ForEach(["Poche", "Téléchargements"], id: \.self) { name in
          let selected = (name == "Poche") != downloads
          Button(name) {
            downloads = name != "Poche"
            if downloads { refresh() }
          }.buttonStyle(.plain).padding(.horizontal, 10).padding(.vertical, 5).background(
            selected ? Color.white.opacity(0.17) : .clear, in: Capsule())
        }
        Spacer()
        if downloads {
          icon("arrow.clockwise", "Actualiser") { refresh() }
        } else {
          Button("Ajouter…") {
            m.pinned = true
            let p = NSOpenPanel()
            p.allowsMultipleSelection = true
            p.canChooseDirectories = true
            p.begin { result in if result == .OK { p.urls.forEach { m.add($0) } } }
          }
        }
      }
      if !feedback.isEmpty { Text(feedback).lineLimit(1) }
      if !downloads && m.files.isEmpty {
        Spacer()
        Label(
          "Dépose des fichiers ici pour les garder à portée de main",
          systemImage: "tray.and.arrow.down"
        ).foregroundStyle(.secondary)
        Spacer()
      }
      ScrollView {
        LazyVStack {
          ForEach(downloads ? recent : m.files, id: \.self) { path in
            let u = URL(fileURLWithPath: path)
            HStack {
              Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().frame(
                width: 24, height: 24)
              Text(u.lastPathComponent).lineLimit(1).truncationMode(.middle).help(path)
              Spacer()
              if FileManager.default.fileExists(atPath: path) {
                icon("folder", "Afficher dans le Finder") {
                  NSWorkspace.shared.activateFileViewerSelecting([u])
                }
                icon("airplayaudio", "AirDrop") {
                  m.pinned = true
                  NSSharingService(named: .sendViaAirDrop)?.perform(withItems: [u])
                }
                Menu("Convertir") {
                  ForEach(["png", "jpeg", "pdf", "txt", "mp4"], id: \.self) { format in
                    Button(format.uppercased()) { convert(u, format) }
                  }
                }.fixedSize()
              } else {
                Text("Introuvable").foregroundStyle(.orange)
              }
              if downloads {
                icon("plus", "Garder") { m.add(u) }
              } else {
                icon("xmark", "Retirer de la poche") { m.files.removeAll { $0 == path } }
              }
            }.contentShape(Rectangle()).onTapGesture(count: 2) { NSWorkspace.shared.open(u) }.onDrag
            { NSItemProvider(object: u as NSURL) }
          }
        }
      }
    }.tile()
  }
  func convert(_ url: URL, _ format: String) {
    let dest = url.deletingLastPathComponent().appendingPathComponent(
      url.deletingPathExtension().lastPathComponent + "-" + UUID().uuidString.prefix(6) + "."
        + format)
    let process = Process()
    switch format {
    case "txt":
      process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
      process.arguments = ["-convert", "txt", "-output", dest.path, url.path]
    case "mp4":
      process.executableURL = URL(fileURLWithPath: "/usr/bin/avconvert")
      process.arguments = [
        "--source", url.path, "--preset", "PresetHighestQuality", "--output", dest.path,
      ]
    default:
      process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
      process.arguments = ["-s", "format", format, url.path, "--out", dest.path]
    }
    feedback = "Conversion en cours…"
    process.terminationHandler = { p in
      DispatchQueue.main.async {
        if p.terminationStatus == 0 && FileManager.default.fileExists(atPath: dest.path) {
          m.add(dest)
          feedback = "Ajouté à la poche"
        } else {
          feedback = "Conversion impossible pour ce fichier"
        }
      }
    }
    do { try process.run() } catch { feedback = error.localizedDescription }
  }
}
struct Prompter: View {
  @StateObject private var voice = Voice()
  @AppStorage("script") var script = ""
  @AppStorage("speed") var speed = 25.0
  @ViewState var playing = false
  @ViewState var offset = 0.0
  @ViewState var height = 0.0
  @ViewState var editing = true
  var body: some View {
    VStack {
      if editing {
        TextEditor(text: $script).font(.title3).scrollContentBackground(.hidden).overlay(
          alignment: .topLeading
        ) {
          if script.isEmpty {
            Text("Colle ton texte ici, puis clique sur Lire.").foregroundStyle(.secondary).padding(
              6
            ).allowsHitTesting(false)
          }
        }
      } else {
        GeometryReader { g in
          Text(script).font(.system(size: 25, weight: .medium)).multilineTextAlignment(.center)
            .frame(width: g.size.width).fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { geo in Color.clear.onAppear { height = geo.size.height } })
            .offset(y: 24 - offset)
        }.clipped().onReceive(Timer.publish(every: 1 / 30, on: .main, in: .common).autoconnect()) {
          _ in
          if playing && voice.moving {
            offset += speed / 30
            if offset > height + 24 {
              playing = false
              offset = 0
            }
          }
        }
      }
      HStack {
        Button(editing ? "Lire" : playing ? "Pause" : "Reprendre") {
          editing = false
          playing.toggle()
        }.disabled(script.isEmpty)
        if !editing {
          Button("Modifier") {
            voice.stop()
            editing = true
            playing = false
            offset = 0
          }
          Button("Début") { offset = 0 }
          Button(voice.listening ? "Micro actif" : voice.error.isEmpty ? "Voix" : voice.error) {
            if voice.listening { voice.stop() } else { voice.start() }
          }
        }
        Spacer()
        Text("Vitesse")
        Slider(value: $speed, in: 6...85).frame(width: 130)
      }
    }.tile().onDisappear { voice.stop() }
  }
}
final class CameraView: NSView {
  let session = AVCaptureSession()
  let queue = DispatchQueue(label: "Titt.video")
  func start() {
    guard let device = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
    else { return }
    session.addInput(input)
    let preview = AVCaptureVideoPreviewLayer(session: session)
    preview.videoGravity = .resizeAspectFill
    if let c = preview.connection, c.isVideoMirroringSupported {
      c.automaticallyAdjustsVideoMirroring = false
      c.isVideoMirrored = true
    }
    wantsLayer = true
    layer = preview
    queue.async { [session] in session.startRunning() }
  }
}
struct Preview: NSViewRepresentable {
  func makeNSView(context: Context) -> CameraView {
    let v = CameraView()
    v.start()
    return v
  }
  func updateNSView(_ v: CameraView, context: Context) {}
  static func dismantleNSView(_ v: CameraView, coordinator: ()) {
    v.queue.async { [session = v.session] in session.stopRunning() }
  }
}
struct Mirror: View {
  @ViewState var live = false
  @ViewState var error = false
  var body: some View {
    HStack {
      if live { Preview().clipShape(RoundedRectangle(cornerRadius: 16)) }
      VStack {
        Button(live ? "Arrêter" : "Activer le miroir") {
          if live {
            live = false
            return
          }
          AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
              live = ok
              error = !ok
            }
          }
        }
        Text(error ? "Autorise la caméra dans Réglages système." : "Sans enregistrement")
          .foregroundStyle(.secondary)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
