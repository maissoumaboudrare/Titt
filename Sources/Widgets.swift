import AVFoundation
import QuickLook
import SwiftUI

struct Tray: View {
  @ObservedObject var m: Model
  @ViewState var feedback = ""
  @AppStorage("trayTab") var tab = 0
  @ViewState var preview: URL?
  @ViewState var addingVideo = false
  @ViewState var trimming: VideoSelection?
  struct VideoSelection: Identifiable {
    let url: URL
    var id: URL { url }
  }
  @ViewState var recent = [String]()
  var items: [String] {
    switch tab {
    case 1: return m.tray
    case 2: return m.files.filter { m.favorites.contains($0) }
    case 3: return recent
    default: return m.files
    }
  }
  func refresh() {
    DispatchQueue.global(qos: .utility).async {
      let root = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
      do {
        let paths = try FileManager.default.contentsOfDirectory(
          at: root, includingPropertiesForKeys: [.contentModificationDateKey],
          options: .skipsHiddenFiles
        )
        .filter { !downloadPartial($0.lastPathComponent) }
        .map {
          (
            $0,
            (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
              ?? .distantPast
          )
        }
        .sorted { $0.1 > $1.1 }.prefix(50).map { $0.0.path }
        DispatchQueue.main.async {
          recent = paths
          feedback = ""
        }
      } catch {
        DispatchQueue.main.async {
          recent = []
          feedback = "Téléchargements inaccessible."
        }
      }
    }
  }
  var body: some View {
    VStack(spacing: 8) {
      HStack(spacing: 5) {
        Picker("Fichiers", selection: $tab) {
          Text("Poche").tag(0)
          Text("Session").tag(1)
          Text("Favoris").tag(2)
          Text("Téléchargements").tag(3)
        }.pickerStyle(.segmented).labelsHidden().onChange(of: tab) {
          feedback = ""
          if tab == 3 { refresh() }
        }
        icon("arrow.down.circle", "Télécharger une vidéo par lien direct") {
          m.pinned = true
          addingVideo = true
        }
        if tab == 3 {
          icon("arrow.clockwise", "Actualiser") { refresh() }
        } else {
          icon("doc.on.clipboard", "Coller des fichiers") {
            let urls =
              NSPasteboard.general.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
            if urls.isEmpty { feedback = "Aucun fichier copié." }
            urls.forEach { add($0) }
          }
          icon("plus", "Ajouter…") {
            m.pinned = true
            let picker = NSOpenPanel()
            picker.allowsMultipleSelection = true
            picker.canChooseDirectories = true
            picker.begin { if $0 == .OK { picker.urls.forEach { add($0) } } }
          }
        }
      }
      VideoTransferStatus(jobs: m.fileJobs)
      if !m.conversion.isEmpty {
        HStack {
          Text(
            "Convertir · "
              + (m.conversion.count == 1
                ? m.conversion[0].lastPathComponent : "\(m.conversion.count) fichiers")
          ).lineLimit(1)
          Spacer()
          Menu("Format") {
            ForEach(["png", "jpeg", "pdf", "txt", "mp4", "zip"], id: \.self) { format in
              Button(format.uppercased()) {
                let items = m.conversion
                m.conversion = []
                convertBatch(items, format)
              }
            }
          }.fixedSize()
          icon("xmark", "Annuler") { m.conversion = [] }
        }.padding(7).background(.blue.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
      }
      if !m.dropMessage.isEmpty {
        HStack {
          Text(m.dropMessage).lineLimit(1)
          icon("xmark", "Fermer") { m.dropMessage = "" }
        }
      }
      if !feedback.isEmpty { Text(feedback).lineLimit(1).font(.caption) }
      if items.isEmpty {
        Spacer()
        Label(
          [
            "Dépose des fichiers pour retrouver leurs liens au prochain lancement.",
            "Ces références disparaissent quand Titt quitte.",
            "Marque un fichier avec l’étoile pour le retrouver ici.", "Aucun fichier récent.",
          ][(0...3).contains(tab) ? tab : 0], systemImage: "tray.and.arrow.down"
        ).foregroundStyle(.secondary)
        Spacer()
      } else {
        ScrollView {
          LazyVStack(spacing: 4) {
            ForEach(items, id: \.self) { path in row(path) }
          }
        }
      }
    }.tile().quickLookPreview($preview).onAppear {
      if !(0...3).contains(tab) { tab = 0 }
      if tab == 3 && !testing { refresh() }
    }.sheet(isPresented: $addingVideo) {
      VideoLinkEditor { raw in m.fileJobs.download(raw) { url in m.videoSaved(url) } }
    }.sheet(item: $trimming) { item in
      VideoTrimEditor(url: item.url) { video, cut in
        m.fileJobs.trim(item.url, video: video, cut: cut) { url in m.videoSaved(url) }
      }
    }
  }
  func add(_ url: URL) {
    m.add(url, temporary: tab == 1)
    if tab == 2 { m.favorites.insert(url.path) }
    feedback = ""
  }
  func row(_ path: String) -> some View {
    let u = URL(fileURLWithPath: path)
    let favorite = m.favorites.contains(path)
    return HStack(spacing: 6) {
      Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().frame(
        width: 24, height: 24)
      Text(u.lastPathComponent).lineLimit(1).truncationMode(.middle).help(path)
      Spacer()
      if FileManager.default.fileExists(atPath: path) {
        icon(favorite ? "star.fill" : "star", "Favoris") {
          if favorite {
            m.favorites.remove(path)
          } else {
            if !m.files.contains(path) { m.add(u) }
            m.favorites.insert(path)
          }
        }.foregroundStyle(favorite ? Color.yellow : Color.white)
        if VideoLink.extensions.contains(u.pathExtension.lowercased()) {
          icon("scissors", "Découper la vidéo") {
            m.pinned = true
            trimming = VideoSelection(url: u)
          }
        }
        icon("eye", "Aperçu rapide") {
          m.pinned = true
          preview = u
        }
        icon("folder", "Afficher dans le Finder") {
          NSWorkspace.shared.activateFileViewerSelecting([u])
        }
        icon("airplayaudio", "AirDrop") {
          m.pinned = true
          NSSharingService(named: .sendViaAirDrop)?.perform(withItems: [u])
        }
        ShareLink(item: u) { Image(systemName: "square.and.arrow.up") }.buttonStyle(.plain).help(
          "Partager")
        Menu {
          ForEach(["png", "jpeg", "pdf", "txt", "mp4", "zip"], id: \.self) { format in
            Button(format.uppercased()) { convertBatch([u], format) }
          }
        } label: {
          Image(systemName: "arrow.triangle.2.circlepath")
        }.fixedSize().help("Convertir ou compresser")
      } else {
        Text("Introuvable").foregroundStyle(.orange)
      }
      if tab == 3 || tab == 1 {
        icon("plus", "Garder dans la poche") {
          m.add(u)
          feedback = "Ajouté à la poche"
        }
      }
      if tab != 3 {
        icon("xmark", "Retirer la référence") {
          if tab == 1 {
            m.tray.removeAll { $0 == path }
          } else {
            if tab == 0 { m.files.removeAll { $0 == path } }
            m.favorites.remove(path)
          }
        }
      }
    }.contentShape(Rectangle()).onTapGesture(count: 2) { NSWorkspace.shared.open(u) }.onDrag {
      NSItemProvider(object: u as NSURL)
    }
  }
  func convertBatch(_ items: [URL], _ format: String, _ index: Int = 0, _ count: Int = 0) {
    guard index < items.count else {
      feedback =
        "\(count) sur \(items.count) ajouté(s) à la poche"
        + (count < items.count ? " · format ou accès incompatible" : "")
      return
    }
    let url = items[index]
    let dest = url.deletingLastPathComponent().appendingPathComponent(
      url.deletingPathExtension().lastPathComponent + "-" + UUID().uuidString.prefix(6) + "."
        + format)
    let process = Process()
    switch format {
    case "zip":
      process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
      process.arguments = ["-c", "-k", "--keepParent", url.path, dest.path]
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
    feedback = "Conversion · \(index+1) / \(items.count)"
    process.terminationHandler = { p in
      DispatchQueue.main.async {
        let ok = p.terminationStatus == 0 && FileManager.default.fileExists(atPath: dest.path)
        if ok { m.add(dest) }
        convertBatch(items, format, index + 1, count + (ok ? 1 : 0))
      }
    }
    do { try process.run() } catch {
      DispatchQueue.main.async { convertBatch(items, format, index + 1, count) }
    }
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
  var edit: () -> Void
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
        }.clipped().task(id: playing) {
          guard playing else { return }
          var stamp = ProcessInfo.processInfo.systemUptime
          while !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(33)) } catch { return }
            let now = ProcessInfo.processInfo.systemUptime
            let dt = min(0.1, now - stamp)
            stamp = now
            if voice.following {
              let target = max(0, voice.fraction * height - 28)
              offset += max(0, target - offset) * min(1, dt * 6)
            } else if voice.moving {
              offset += speed * dt
            }
            if offset > height + 24 || (voice.following && voice.fraction >= 1) {
              playing = false
              voice.stop()
              offset = 0
              break
            }
          }
        }
        if !voice.error.isEmpty { Text(voice.error).font(.caption).foregroundStyle(.orange) }
      }
      HStack {
        Button(editing ? "Lire" : playing ? "Pause" : "Reprendre") {
          editing = false
          playing.toggle()
          if !playing { voice.stop() }
        }.disabled(script.isEmpty)
        if editing { icon("arrow.up.left.and.arrow.down.right", "Éditeur", edit) }
        if !editing {
          Button("Modifier") {
            voice.stop()
            editing = true
            playing = false
            offset = 0
          }
          Button("Début") {
            voice.stop()
            offset = 0
          }
          if voice.listening {
            Button(voice.following ? "Arrêter le suivi" : "Arrêter le micro") { voice.stop() }
          } else {
            Menu("Voix") {
              Button("Niveau sonore") { voice.start() }
              Button("Suivre les mots · français local") {
                voice.start(script: script, from: offset / max(1, height))
              }
            }.fixedSize().disabled(!playing)
          }
        }
        Spacer()
        Text("Vitesse")
        Slider(value: $speed, in: 6...85).frame(width: 130)
      }
    }.tile().onDisappear { voice.stop() }
      .onChange(of: voice.error) { if !voice.error.isEmpty { playing = false } }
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

struct LargeEditor: View {
  let prompter: Bool
  @AppStorage("note") var note = ""
  @AppStorage("script") var script = ""
  @AppStorage("scripts") var scripts = Data()
  @ViewState var name = ""
  var saved: [String: String] {
    (try? JSONDecoder().decode([String: String].self, from: scripts)) ?? [:]
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if prompter {
        HStack {
          Menu("Scripts") {
            ForEach(saved.keys.sorted(), id: \.self) { key in
              Button(key) {
                name = key
                script = saved[key] ?? ""
              }
            }
          }.fixedSize()
          TextField("Nom du script", text: $name)
          Button("Sauver une copie") {
            var next = saved
            next[name] = script
            if let data = try? JSONEncoder().encode(next) { scripts = data }
          }.disabled(
            name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saved[name] != nil)
        }
      }
      TextEditor(text: prompter ? $script : $note).font(.title3).padding(10).background(
        .background, in: RoundedRectangle(cornerRadius: 12))
      Text("Brouillon enregistré sur ce Mac").font(.caption).foregroundStyle(.secondary)
    }.padding(20).frame(minWidth: 450, minHeight: 320)
  }
}
