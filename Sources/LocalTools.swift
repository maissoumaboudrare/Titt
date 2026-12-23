import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct ClipShelf: View {
  @ObservedObject var model: Model
  let close: () -> Void
  @AppStorage("clips") var active = false
  @ViewState var filter = ""
  @ViewState var category = 0
  @ViewState var recentFirst = true
  var results: [String] {
    guard active else { return [] }
    let items = model.clips.filter { text in
      let link = text.hasPrefix("https://") || text.hasPrefix("http://")
      return (filter.isEmpty || text.localizedCaseInsensitiveContains(filter))
        && (category == 0 || category == 1 && link || category == 2 && !link
          || category == 3 && model.starred.contains(text))
    }
    return recentFirst ? items : Array(items.reversed())
  }
  var body: some View {
    VStack(spacing: 12) {
      HStack {
        Text("Presse-papiers").font(.headline)
        if active {
          TextField("Rechercher", text: $filter).textFieldStyle(.roundedBorder)
          Picker("Filtre", selection: $category) {
            Text("Tout").tag(0)
            Text("Liens").tag(1)
            Text("Texte").tag(2)
            Text("Favoris").tag(3)
          }.pickerStyle(.segmented).labelsHidden().frame(width: 225)
          icon(recentFirst ? "arrow.down" : "arrow.up", "Inverser le tri") { recentFirst.toggle() }
          Button("Effacer") { model.clips = [] }
        }
        Spacer(minLength: 0)
        icon("xmark.circle", "Fermer", close)
      }
      if !active {
        Text("L’historique est désactivé. Active-le dans Notes ou dans les réglages Fichiers.")
          .frame(maxHeight: .infinity)
      } else if results.isEmpty {
        Text("Aucun extrait à afficher").foregroundStyle(.secondary).frame(maxHeight: .infinity)
      } else {
        ScrollView(.horizontal) {
          LazyHStack(spacing: 10) {
            ForEach(results, id: \.self) { value in
              VStack(alignment: .leading, spacing: 4) {
                HStack {
                  Text("\(value.count) caractères").font(.caption).foregroundStyle(.secondary)
                  Spacer()
                  icon(model.starred.contains(value) ? "star.fill" : "star", "Favori de session") {
                    if !model.starred.insert(value).inserted { model.starred.remove(value) }
                  }.foregroundStyle(.yellow)
                  icon("xmark", "Retirer") { model.clips.removeAll { $0 == value } }
                }
                Button {
                  NSPasteboard.general.clearContents()
                  NSPasteboard.general.setString(value, forType: .string)
                  close()
                } label: {
                  Text(String(value.prefix(400))).lineLimit(4).frame(
                    maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading
                  ).contentShape(Rectangle())
                }.buttonStyle(.plain).help("Copier")
              }.padding(12).frame(width: 195, height: 120).background(
                .white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
            }
          }
        }
      }
    }.padding(18).background(.black.opacity(0.95), in: RoundedRectangle(cornerRadius: 24))
      .preferredColorScheme(.dark)
  }
}
extension Delegate {
  @objc func toggleShelf() {
    if let shelf, shelf.isVisible {
      shelf.orderOut(nil)
      shelf.contentView = nil
      return
    }
    guard
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    let frame = screen.visibleFrame
    let size = CGSize(width: min(860, frame.width - 24), height: 214)
    let rect = CGRect(
      x: frame.midX - size.width / 2, y: frame.minY + 12, width: size.width, height: size.height)
    let w =
      shelf
      ?? Panel(
        contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
        defer: false)
    shelf = w
    w.level = .floating
    w.isOpaque = false
    w.backgroundColor = .clear
    w.hidesOnDeactivate = false
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    w.hide = { [weak w] in
      w?.orderOut(nil)
      w?.contentView = nil
    }
    w.setFrame(rect, display: true)
    let host = NSHostingView(rootView: ClipShelf(model: m, close: w.hide))
    host.sizingOptions = []
    w.contentView = host
    w.makeKeyAndOrderFront(nil)
  }
}

final class FocusAudio: ObservableObject {
  @Published var file = prefs.string(forKey: "focusAudioFile") ?? ""
  @Published var enabled = prefs.bool(forKey: "focusAudioEnabled")
  @Published var error = ""
  private var player: AVAudioPlayer?
  func update(_ model: Model) {
    guard !testing else { return }
    player?.stop()
    player = nil
    error = ""
    guard enabled, !file.isEmpty, model.clock.end != nil, model.cycle.active,
      model.cycle.phase % 2 == 0
    else { return }
    do {
      let audio = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: file))
      audio.numberOfLoops = -1
      audio.volume = 0.25
      if audio.play() { player = audio } else { error = "Lecture indisponible." }
    } catch { self.error = "Fichier indisponible. Choisis un autre morceau." }
  }
}
struct FocusAudioOptions: View {
  @ObservedObject var audio: FocusAudio
  let model: Model
  var body: some View {
    Section("Musique locale du Pomodoro") {
      HStack {
        Button("Choisir un fichier…") {
          let picker = NSOpenPanel()
          picker.allowedContentTypes = [.audio]
          picker.begin { result in
            guard result == .OK, let url = picker.url else { return }
            audio.file = url.path
            prefs.set(url.path, forKey: "focusAudioFile")
            audio.update(model)
          }
        }
        if !audio.file.isEmpty {
          Text(URL(fileURLWithPath: audio.file).lastPathComponent).lineLimit(1)
          icon("xmark", "Oublier le fichier") {
            audio.enabled = false
            audio.file = ""
            prefs.removeObject(forKey: "focusAudioFile")
            prefs.set(false, forKey: "focusAudioEnabled")
            audio.update(model)
          }
        }
      }
      Toggle("Lire en boucle pendant les phases de travail", isOn: $audio.enabled).disabled(
        audio.file.isEmpty
      )
      .onChange(of: audio.enabled) {
        prefs.set(audio.enabled, forKey: "focusAudioEnabled")
        audio.update(model)
      }
      if !audio.error.isEmpty { Text(audio.error).foregroundStyle(.orange) }
    }
  }
}
