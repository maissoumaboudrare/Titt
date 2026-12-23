import SwiftUI

enum MusicDetail { case none, options, lyrics, queue, playlists }

struct MusicWorkspace: View {
  @ObservedObject var media: Media
  @Binding var detail: MusicDetail
  @Environment(\.accessibilityReduceMotion) var reduced
  private var state: Playback { media.playback }
  private var animated: Bool { !reduced && !testing }
  private var motion: Animation? { animated ? .spring(response: 0.34, dampingFraction: 0.87) : nil }
  private var isDeezer: Bool {
    media.source.web || media.source == .integrated || media.source == .desktop
  }
  func select(_ panel: MusicDetail) {
    if detail == panel {
      detail = .none
      return
    }
    detail = panel
    if panel == .lyrics && state.lyric.isEmpty && media.can(.lyrics) { media.perform(.lyrics) }
    if panel == .queue && state.entries.isEmpty && state.upcoming.isEmpty && media.can(.queue) {
      media.perform(.queue)
    }
  }
  var body: some View {
    HStack(spacing: 16) {
      player.frame(maxWidth: .infinity)
      if detail != .none {
        Divider().padding(.vertical, 8)
        sidePanel
          .frame(width: detail == .playlists ? 338 : detail == .options ? 264 : 236)
          .transition(
            animated
              ? .asymmetric(insertion: .opacity.combined(with: .offset(x: 18)), removal: .opacity)
              : .identity
          )
          .id(detail)
      }
    }
    .onChange(of: media.source) { if detail != .options { detail = .none } }
    .onDisappear { media.adjusting = false }
  }
  var player: some View {
    VStack(spacing: 6) {
      Spacer(minLength: 0)
      HStack(spacing: 13) {
        Button {
          select(.options)
        } label: {
          Cover(url: state.artworkURL, size: 62)
            .id(state.artworkURL)
            .transition(animated ? .opacity.combined(with: .scale(scale: 0.92)) : .identity)
            .animation(motion, value: state.artworkURL)
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.13)))
            .scaleEffect(state.playing == false ? 0.90 : 1)
            .animation(motion, value: state.playing)
        }.buttonStyle(.plain).help("Lecteurs et sorties audio")
        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 4) {
            Text(
              state.title.isEmpty
                ? (media.track.isEmpty ? media.source.rawValue : media.track) : state.title
            )
            .font(.system(size: 16, weight: .semibold)).lineLimit(1)
            .contentTransition(.opacity).animation(motion, value: state.title)
            if let loved = state.favorite {
              icon(loved ? "heart.fill" : "heart", "Favoris") { media.perform(.favorite) }
                .foregroundStyle(loved ? Color.pink : .white.opacity(0.7)).disabled(
                  !media.can(.favorite)
                )
                .symbolEffect(.bounce, value: animated && loved)
            }
          }
          Text(state.artist.isEmpty ? media.hint : state.artist)
            .foregroundStyle(.white.opacity(0.69)).lineLimit(state.artist.isEmpty ? 2 : 1)
          if !state.album.isEmpty {
            Text(state.album).foregroundStyle(.tertiary).font(.caption).lineLimit(1)
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
        if state.playing != nil {
          PlayingMark(playing: state.playing == true).foregroundStyle(.white.opacity(0.8))
        }
      }
      if !media.commandFeedback.isEmpty {
        Text(media.commandFeedback).font(.caption).foregroundStyle(.orange).lineLimit(1).help(
          media.commandFeedback)
      } else if let total = state.duration, state.elapsed != nil {
        MusicProgress(media: media, total: total)
      }
      Spacer(minLength: 0)
      if !media.enabled && !media.usesGlobalKeys && !(testing && !media.track.isEmpty) {
        HStack {
          Button("Activer le suivi") { media.enabled = true }.buttonStyle(.borderedProminent).tint(
            .white
          ).foregroundStyle(.black)
          if isDeezer { Button("Playlists") { select(.playlists) } }
          Button("Lecteurs") { select(.options) }
        }
      } else if media.track.isEmpty && !media.can(.toggle) && !media.usesGlobalKeys {
        HStack {
          Button("Ouvrir le lecteur") { media.launch() }
          Button("Réessayer") { media.retry() }
          Button("Options") { select(.options) }
        }
      } else {
        HStack(spacing: 4) {
          if isDeezer {
            icon("text.quote", "Paroles") { select(.lyrics) }
              .foregroundStyle(detail == .lyrics ? Color.mint : .white)
              .disabled(!state.lyrics && state.lyric.isEmpty && detail != .lyrics)
            icon("list.bullet", "File d’attente") { select(.queue) }
              .foregroundStyle(detail == .queue ? Color.mint : .white)
              .disabled(
                !state.queue && state.entries.isEmpty && state.upcoming.isEmpty && detail != .queue)
          }
          Spacer(minLength: 0)
          control(.shuffle, "shuffle", "Lecture aléatoire", state.shuffled == true)
          Spacer(minLength: 0)
          control(.previous, "backward.fill", "Précédent")
          Spacer(minLength: 0)
          Button {
            media.perform(.toggle)
          } label: {
            Image(
              systemName: state.playing == true
                ? "pause.fill" : state.playing == false ? "play.fill" : "playpause.fill"
            )
            .font(.system(size: 17, weight: .semibold)).contentTransition(.symbolEffect(.replace))
            .frame(width: 40, height: 40).background(.white.opacity(0.16), in: Circle())
          }.buttonStyle(TransportStyle()).disabled(!media.can(.toggle)).help("Lecture ou pause")
            .accessibilityLabel("Lecture ou pause")
          Spacer(minLength: 0)
          control(.next, "forward.fill", "Suivant")
          Spacer(minLength: 0)
          control(.repeatMode, "repeat", "Répétition", state.repeating == true)
          Spacer(minLength: 0)
          if isDeezer {
            icon("music.note.list", "Mes playlists") { select(.playlists) }
              .foregroundStyle(detail == .playlists ? Color.mint : .white)
          }
          icon("airplayaudio", "Volume et sortie audio") { select(.options) }
            .foregroundStyle(detail == .options ? Color.mint : .white)
        }
      }
      Spacer(minLength: 0)
    }.padding(.horizontal, 4)
  }
  func control(
    _ action: PlaybackAction, _ symbol: String, _ title: String, _ selected: Bool = false
  ) -> some View {
    Button {
      media.perform(action)
    } label: {
      Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).frame(
        width: 26, height: 30
      )
      .foregroundStyle(selected ? Color.mint : .white)
      .contentShape(Rectangle())
    }.buttonStyle(TransportStyle()).disabled(!media.can(action)).help(title).accessibilityLabel(
      title)
  }
  @ViewBuilder var sidePanel: some View {
    switch detail {
    case .options: MusicOptions(media: media) { detail = .playlists }
    case .playlists: PlaylistShelf(media: media) { detail = .options }
    case .lyrics:
      if state.lyric.isEmpty {
        empty("Paroles", "Ouvre les paroles synchronisées dans Deezer.")
      } else {
        VStack(alignment: .leading, spacing: 10) {
          Text(state.previousLine).foregroundStyle(.white.opacity(0.35)).lineLimit(1)
          Text(state.lyric).font(.system(size: 17, weight: .bold)).lineLimit(3).fixedSize(
            horizontal: false, vertical: true
          )
          .id(state.lyric).transition(
            animated
              ? .asymmetric(insertion: .offset(y: 10).combined(with: .opacity), removal: .opacity)
              : .identity)
          Text(state.nextLine).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
        }.font(.headline).frame(maxWidth: .infinity, alignment: .leading).animation(
          motion, value: state.lyric)
      }
    case .queue:
      if state.entries.isEmpty && state.upcoming.isEmpty {
        empty("File d’attente", "Ouvre la file dans Deezer pour lire les titres visibles.")
      } else {
        VStack(alignment: .leading, spacing: 7) {
          Text("À suivre").font(.headline)
          if state.entries.isEmpty { Text(state.upcoming).lineLimit(2) }
          ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
              ForEach(Array(state.entries.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 7) {
                  if let token = item.token {
                    icon("play.fill", "Lire ce morceau") { media.perform(.entry(token)) }.disabled(
                      !media.can(.entry(token)))
                  } else {
                    Text("\(index+1)").monospacedDigit().foregroundStyle(.tertiary).frame(width: 24)
                  }
                  VStack(alignment: .leading) {
                    Text(item.name).fontWeight(.medium).lineLimit(1)
                    if !item.artist.isEmpty {
                      Text(item.artist).foregroundStyle(.secondary).font(.caption).lineLimit(1)
                    }
                  }
                }
              }
            }
          }
        }.padding(.vertical, 6)
      }
    case .none: EmptyView()
    }
  }
  func empty(_ title: String, _ hint: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).bold()
      Text(hint).foregroundStyle(.secondary)
      Button("Afficher le lecteur") { media.revealPlayer() }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct TransportStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var reduced
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(enabled ? configuration.isPressed ? 0.65 : 1 : 0.28)
      .scaleEffect(configuration.isPressed && !reduced ? 0.85 : 1)
      .animation(
        reduced || testing ? nil : .spring(response: 0.21, dampingFraction: 0.72),
        value: configuration.isPressed)
  }
}

private struct MusicProgress: View {
  @ObservedObject var media: Media
  let total: Double
  @ViewState private var position: Double?
  var body: some View {
    TimelineView(.periodic(from: .now, by: media.playback.playing == true && !testing ? 0.5 : 3600))
    { clock in
      let time = max(0, min(total, position ?? media.position(at: clock.date) ?? 0))
      HStack(spacing: 8) {
        Text(remainingTime(time))
        SeekBar(
          seconds: time, duration: total,
          enabled: media.playback.seekable && !media.isCommandPending
        ) { value, commit in
          media.adjusting = !commit
          position = commit ? nil : value
          if commit { media.perform(.seek(value)) }
        }
        Text("−" + remainingTime(total - time))
      }.font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
        .monospacedDigit()
    }.onDisappear { media.adjusting = false }
  }
}

private struct SeekBar: View {
  let seconds: Double
  let duration: Double
  let enabled: Bool
  let change: (Double, Bool) -> Void
  @ViewState var hover = false
  @ViewState var dragging = false
  @Environment(\.accessibilityReduceMotion) var reduced
  var body: some View {
    GeometryReader { geo in
      let width = max(1, geo.size.width)
      let active = enabled && (hover || dragging)
      let fill = width * seconds / duration
      ZStack(alignment: .leading) {
        Capsule().fill(.white.opacity(0.20))
        Capsule().fill(.white.opacity(enabled ? 0.94 : 0.56)).frame(width: fill)
        if active {
          Circle().fill(.white).frame(width: 11, height: 11).offset(
            x: max(0, min(width - 11, fill - 5.5)))
        }
      }.frame(height: active ? 7 : 4).frame(height: 20)
        .animation(
          reduced || testing ? nil : .spring(response: 0.22, dampingFraction: 0.82), value: active
        )
        .contentShape(Rectangle()).onHover { hover = $0 }
        .gesture(
          DragGesture(minimumDistance: 0).onChanged { event in
            guard enabled else { return }
            dragging = true
            change(seekPosition(event.location.x, width, duration), false)
          }.onEnded { event in
            dragging = false
            if enabled { change(seekPosition(event.location.x, width, duration), true) }
          })
    }.frame(height: 20)
      .accessibilityElement(children: .ignore).accessibilityLabel("Position").accessibilityValue(
        remainingTime(seconds)
      )
      .accessibilityAdjustableAction { direction in
        guard enabled else { return }
        change(max(0, min(duration, seconds + (direction == .increment ? 5 : -5))), true)
      }
  }
}

private struct MusicOptions: View {
  @ObservedObject var media: Media
  let library: () -> Void
  @ViewState var volume: Double?
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Picker("Source", selection: $media.source) {
            ForEach(Player.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }.labelsHidden()
          if media.source != .system {
            icon("arrow.up.right", "Afficher le lecteur") { media.revealPlayer() }
          }
          icon("arrow.clockwise", "Réessayer") { media.retry() }
        }
        if media.source != .system {
          Toggle(
            media.source == .desktop ? "Suivi via Accessibilité" : "Suivre le lecteur",
            isOn: $media.enabled)
        }
        if media.source == .desktop {
          Toggle("Cibler uniquement Deezer", isOn: $media.desktopControls).help(
            "Cherche les contrôles du lecteur via Accessibilité. Aucune touche globale dans ce mode."
          )
        }
        if media.source.web {
          Toggle("Accès avancé à Deezer", isOn: $media.browserDetails).help(
            "Nécessite JavaScript via événements Apple dans le navigateur.")
        }
        if media.source.web || media.source == .integrated || media.source == .desktop {
          HStack {
            Button("Mes playlists", action: library)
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
            }.accessibilityLabel("Volume du lecteur")
          }
        }
        OutputPicker()
        if #available(macOS 14.2, *) { Visualizer() }
      }.padding(.vertical, 4)
    }.onChange(of: media.source) { volume = nil }.onDisappear { media.adjusting = false }
  }
}

struct PlaylistShelf: View {
  @ObservedObject var media: Media
  let close: () -> Void
  @AppStorage("savedPlaylists") private var saved = Data()
  @ViewState var url = ""
  @ViewState var name = ""
  @ViewState var result = ""
  @ViewState private var found = [PlaylistEntry]()
  @ViewState private var selection = Set<String>()
  @ViewState private var filter = ""
  @ViewState private var importing = false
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
        if !found.isEmpty {
          Button("Annuler") {
            found = []
            filter = ""
            result = ""
          }
          Button("Ajouter (\(selection.count))") {
            let existing = Set(entries.map(\.id))
            let added = found.filter { selection.contains($0.id) && !existing.contains($0.id) }
            save(added + entries)
            found = []
            filter = ""
            result = "\(added.count) lien(s) ajouté(s) sur ce Mac."
          }.disabled(selection.isEmpty)
        } else if media.source != .desktop {
          Button("Deezer") { media.library { result = $0 } }.help(
            "Ouvrir tes playlists dans Deezer")
          Button(importing ? "Lecture…" : "Importer") {
            importing = true
            media.importPlaylists { items, message in
              importing = false
              let existing = Set(entries.map(\.id))
              found = items.filter { !existing.contains($0.id) }
              selection = []
              filter = ""
              result =
                !items.isEmpty && found.isEmpty ? "Ces playlists sont déjà enregistrées." : message
            }
          }.disabled(importing).help("Choisir les liens de playlists de la page Deezer.")
        }
      }
      if !found.isEmpty {
        TextField("Rechercher dans les listes détectées", text: $filter)
        HStack {
          Text("Sélectionne les listes à conserver.").font(.caption)
          Spacer()
          Button("Tout cocher") {
            selection.formUnion(
              found.filter { filter.isEmpty || $0.name.localizedCaseInsensitiveContains(filter) }
                .map(\.id))
          }.controlSize(.small)
        }
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 6) {
            ForEach(
              found.filter { filter.isEmpty || $0.name.localizedCaseInsensitiveContains(filter) }
            ) { item in
              Toggle(
                item.name,
                isOn: Binding(
                  get: { selection.contains(item.id) },
                  set: { on in
                    if on { selection.insert(item.id) } else { selection.remove(item.id) }
                  })
              ).lineLimit(1)
            }
          }
        }
      } else {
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
        if entries.count > 3 { TextField("Filtrer mes playlists", text: $filter) }
        ScrollView {
          LazyVStack {
            ForEach(
              entries.filter {
                entries.count <= 3 || filter.isEmpty
                  || $0.name.localizedCaseInsensitiveContains(filter)
              }
            ) { item in
              HStack {
                if media.playback.playablePlaylist == item.id {
                  icon("play.circle.fill", "Écouter la playlist ouverte") {
                    media.perform(.start(item.id))
                  }
                }
                Button(item.name) { media.openPlaylist(item) }.buttonStyle(.plain).lineLimit(1)
                Spacer()
                icon("xmark", "Oublier ce lien") { save(entries.filter { $0.id != item.id }) }
              }
            }
          }
        }
      }
    }.padding(.vertical, 5)
      .onChange(of: media.enabled) {
        importing = false
        found = []
      }
      .onChange(of: media.browserDetails) {
        importing = false
        found = []
      }
  }
}
