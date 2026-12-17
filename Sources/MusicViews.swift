import SwiftUI

struct MusicCard: View {
  @ObservedObject var media: Media
  let compact: Bool
  var details: () -> Void
  private var state: Playback { media.playback }
  @ViewState private var position: Double?
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack(spacing: 10) {
        Group {
          if let url = state.artworkURL {
            AsyncImage(url: url) { image in
              image.resizable().scaledToFill()
            } placeholder: {
              Image(systemName: "music.note")
            }
          } else {
            Image(systemName: "music.note").font(.title2).foregroundStyle(.mint)
          }
        }.frame(width: compact ? 38 : 54, height: compact ? 38 : 54)
          .background(.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 3) {
          Text(
            state.title.isEmpty
              ? (media.track.isEmpty ? media.source.rawValue : media.track) : state.title
          )
          .font(.headline).lineLimit(1)
          Text(
            state.artist.isEmpty
              ? media.hint
              : [state.artist, state.album].filter { !$0.isEmpty }.joined(separator: " · ")
          )
          .font(.callout).foregroundStyle(.secondary).lineLimit(2)
        }.frame(maxWidth: .infinity, alignment: .leading)
        if compact {
          icon("arrow.up.right", "Détails", details)
        } else if let loved = state.favorite {
          icon(loved ? "heart.fill" : "heart", "Favoris") { media.perform(.favorite) }
            .foregroundStyle(.pink)
        }
      }.contentShape(Rectangle()).onTapGesture(perform: details)
      if !compact {
        if let total = state.duration, let elapsed = state.elapsed {
          HStack(spacing: 6) {
            let at = position ?? elapsed
            Text(remainingTime(at))
            Slider(value: Binding(get: { min(total, at) }, set: { position = $0 }), in: 0...total) {
              dragging in
              media.adjusting = dragging
              if !dragging {
                if let position { media.perform(.seek(position)) }
                position = nil
              }
            }.disabled(!state.seekable)
            Text("−" + remainingTime(max(0, total - at)))
          }.font(.caption).monospacedDigit()
        }
        if !state.lyric.isEmpty {
          Text(state.lyric).lineLimit(2).foregroundStyle(.mint)
        } else if !state.upcoming.isEmpty {
          Text("Ensuite · " + state.upcoming).lineLimit(1)
        }
        if !media.commandFeedback.isEmpty {
          Text(media.commandFeedback).font(.caption).foregroundStyle(.orange).lineLimit(2)
        }
      }
      Spacer(minLength: 0)
      if !media.enabled && !media.source.usesSystemKeys {
        Button("Activer le suivi") { media.enabled = true }.frame(maxWidth: .infinity)
      } else {
        HStack(spacing: 30) {
          Spacer()
          icon("backward.fill", "Précédent") { media.perform(.previous) }.disabled(
            !media.can(.previous))
          icon(
            state.playing == true
              ? "pause.fill" : state.playing == false ? "play.fill" : "playpause.fill",
            "Lecture ou pause"
          ) {
            media.perform(.toggle)
          }.padding(8).background(.white.opacity(0.11), in: Circle()).foregroundStyle(.white)
            .disabled(
              !media.can(.toggle))
          icon("forward.fill", "Suivant") { media.perform(.next) }.disabled(!media.can(.next))
          Spacer()
        }
      }
    }.padding(10).onChange(of: media.source) { position = nil }.onDisappear {
      media.adjusting = false
    }
  }
}

struct MusicDashboard: View {
  @ObservedObject var media: Media
  @ViewState var volume: Double?
  @ViewState var library = false
  var body: some View {
    HStack(spacing: 10) {
      if library {
        PlaylistShelf(media: media) { library = false }
      } else {
        MusicCard(media: media, compact: false) { if media.source != .system { media.launch() } }
      }
      VStack(alignment: .leading, spacing: 5) {
        HStack {
          Picker("Source", selection: $media.source) {
            ForEach(Player.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }.labelsHidden()
          if media.source != .system {
            icon("arrow.up.right", "Ouvrir le lecteur") { media.launch() }
          }
          icon("arrow.clockwise", "Réessayer") { media.retry() }
        }
        if media.source != .system {
          Toggle(
            media.source == .desktop ? "Lire le titre de la fenêtre" : "Suivre le lecteur",
            isOn: $media.enabled)
        }
        if media.source.web {
          Toggle("Accès avancé à Deezer", isOn: $media.browserDetails).help(
            "Nécessite JavaScript via événements Apple dans le navigateur.")
        }
        if media.source.web || media.source == .integrated || media.source == .desktop {
          HStack {
            Button("Playlists") { library.toggle() }
            if media.playback.lyrics { Button("Paroles") { media.perform(.lyrics) } }
            if media.playback.queue {
              icon("list.bullet", "File d’attente") { media.perform(.queue) }
            }
            if media.source == .integrated && media.deezer.isOpen {
              icon("stop.circle", "Fermer Deezer") { media.closeIntegrated() }
            }
          }
        }
        if let v = media.playback.volume {
          HStack {
            Image(systemName: "speaker.wave.2")
            Slider(value: Binding(get: { volume ?? v }, set: { volume = $0 }), in: 0...1) {
              editing in
              media.adjusting = editing
              if !editing {
                if let volume { media.perform(.volume(volume)) }
                volume = nil
              }
            }
          }
        }
        OutputPicker()
        if #available(macOS 14.2, *) { Visualizer() }
        Spacer(minLength: 0)
      }.tile().frame(width: 266)
    }.onChange(of: media.source) {
      volume = nil
      library = false
    }
  }
}

struct PlaylistShelf: View {
  @ObservedObject var media: Media
  let close: () -> Void
  @AppStorage("savedPlaylists") private var saved = Data()
  @ViewState var url = ""
  @ViewState var name = ""
  @ViewState var result = ""
  private var entries: [PlaylistEntry] {
    (try? JSONDecoder().decode([PlaylistEntry].self, from: saved)) ?? []
  }
  private func save(_ items: [PlaylistEntry]) {
    if let data = try? JSONEncoder().encode(items) { saved = data }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        icon("chevron.left", "Retour", close)
        Text("Mes playlists").bold()
        Spacer()
        if media.source != .desktop {
          Button("Importer") {
            media.importPlaylists { items, message in
              var merged = entries
              for item in items where !merged.contains(where: { $0.id == item.id }) {
                merged.append(item)
              }
              if !items.isEmpty { save(merged) }
              result = message
            }
          }.help("Lis les liens des playlists visibles dans ta page Deezer.")
        }
      }
      HStack {
        TextField("Nom", text: $name).frame(maxWidth: 80)
        TextField("Lien Deezer", text: $url)
        icon("plus", "Garder ce lien") {
          guard let item = PlaylistEntry.parse(url, name: name) else {
            result = "Lien Deezer /playlist/… requis"
            return
          }
          save([item] + entries.filter { $0.id != item.id })
          url = ""
          name = ""
          result = ""
        }
      }
      Text(
        result.isEmpty
          ? "Ouvre tes playlists dans Deezer puis importe les liens visibles, ou colle un lien."
          : result
      )
      .font(.caption).foregroundStyle(.secondary).lineLimit(2)
      ScrollView {
        ForEach(entries) { item in
          HStack {
            Button(item.name) { media.openPlaylist(item) }.buttonStyle(.plain).lineLimit(1)
            Spacer()
            icon("xmark", "Oublier ce lien") { save(entries.filter { $0.id != item.id }) }
          }
        }
      }
    }.tile()
  }
}
