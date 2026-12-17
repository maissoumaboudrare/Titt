import EventKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

typealias ViewState<T> = SwiftUI.State<T>

let labels = [
  "Accueil", "Musique", "Agenda", "Fichiers", "Focus", "Notes", "Prompteur", "Miroir", "Réglages",
]
let symbols = [
  "square.grid.2x2.fill", "music.note", "calendar", "tray.fill", "timer", "note.text",
  "text.alignleft", "camera.fill", "slider.horizontal.3",
]
let colors: [Color] = [Color(red: 0.44, green: 0.94, blue: 0.79), .orange, .pink, .cyan, .purple]
func icon(_ name: String, _ help: String, _ action: @escaping () -> Void) -> some View {
  Button(action: action) {
    Image(systemName: name).frame(width: 24, height: 24).contentShape(Rectangle())
  }.buttonStyle(.plain).help(help).accessibilityLabel(help)
}
extension View {
  func tile() -> some View {
    self.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(14)
      .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 17))
  }
}
struct Root: View {
  @ObservedObject var m: Model
  @ObservedObject var media: Media
  @ViewState private var pending: DispatchWorkItem?
  @ViewState private var drop = false
  @AppStorage("hover") var hover = true
  @AppStorage("glass") var glass = false
  @AppStorage("tint") var tint = 0
  @AppStorage("clips") var clips = false
  @AppStorage("note") var note = ""
  @AppStorage("hidden") var hidden = ""
  @ViewState var startup = SMAppService.mainApp.status == .enabled
  @ViewState var warning = ""
  var accent: Color { colors.indices.contains(tint) ? colors[tint] : colors[0] }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        if m.expanded {
          Text("TITT").tracking(3).fontWeight(.heavy).foregroundStyle(accent)
          Spacer()
        } else {
          Group {
            if media.track.isEmpty {
              Image(systemName: "eye.fill")
            } else {
              Text(media.track).lineLimit(1).font(.caption.bold()).help(media.track)
            }
          }.foregroundStyle(accent).frame(width: 57).padding(.leading, 6)
          Spacer(minLength: m.gap)
        }
        if m.expanded {
          icon(m.pinned ? "pin.fill" : "pin", "Épingler") { m.pinned.toggle() }.foregroundStyle(
            m.pinned ? accent : Color.white.opacity(0.7))
          icon("chevron.up", "Replier") { m.show(false) }
        } else {
          Text(m.finished ? "Fin" : m.clock.end != nil ? m.clock.label : m.charge).monospacedDigit()
            .frame(width: 63)
        }
      }.padding(.horizontal, m.expanded ? 18 : 0).frame(height: m.top + 4).contentShape(Rectangle())
        .onTapGesture {
          if !m.expanded {
            m.show(true)
            m.pinned = true
          }
        }
      if m.expanded {
        HStack(spacing: 4) {
          ForEach(labels.indices, id: \.self) { i in
            if !hidden.contains(String(i)) || i == 8 || i == 0 {
              icon(symbols[i], labels[i]) { m.page = i }.frame(width: 34, height: 30).background(
                m.page == i ? accent : .clear, in: Capsule()
              ).foregroundStyle(m.page == i ? Color.black : Color.white.opacity(0.75))
            }
          }
          Spacer()
          Text(labels[m.page]).bold().foregroundStyle(accent)
        }.padding(.horizontal, 18).padding(.bottom, 10)
        content.id(m.page).padding(.horizontal, 14).padding(.bottom, 14).frame(height: 224)
      }
    }.font(.system(size: 13, design: .rounded)).foregroundStyle(.white).tint(accent)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .background {
        if glass && m.expanded {
          Rectangle().fill(.ultraThinMaterial).overlay(.black.opacity(0.55))
        } else {
          Color.black
        }
      }
      .clipShape(
        UnevenRoundedRectangle(
          bottomLeadingRadius: m.expanded ? 26 : 13, bottomTrailingRadius: m.expanded ? 26 : 13)
      )
      .overlay { if drop { RoundedRectangle(cornerRadius: 20).stroke(accent, lineWidth: 3) } }
      .onHover { inside in
        pending?.cancel()
        if inside && !hover || !inside && m.pinned { return }
        let work = DispatchWorkItem {
          if inside && !m.expanded { m.show(true) }
          if !inside && !m.pinned && !drop && m.expanded { m.show(false) }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (inside ? 0.13 : 0.55), execute: work)
      }
      .onDrop(of: [UTType.fileURL], isTargeted: $drop) { providers in
        m.page = 3
        m.show(true)
        m.pinned = true
        for provider in providers {
          provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
            if let data, let u = URL(dataRepresentation: data, relativeTo: nil) {
              DispatchQueue.main.async { m.add(u) }
            }
          }
        }
        return true
      }
      .environment(\.colorScheme, .dark).contextMenu {
        Button("Personnaliser") {
          m.page = 8
          m.show(true)
          m.pinned = true
        }
        Button("Quitter Titt") { NSApp.terminate(nil) }
      }
  }
  @ViewBuilder var content: some View {
    switch m.page {
    case 0:
      HStack(spacing: 10) {
        VStack(spacing: 8) {
          music
          HStack {
            Image(systemName: "timer")
            Text(m.clock.label).monospacedDigit()
            Spacer()
            Button(m.clock.end == nil ? "Démarrer" : "Pause") { toggleTimer() }
            icon("arrow.up.right", "Focus") { m.page = 4 }
          }.padding(.horizontal, 12).frame(height: 46).background(
            .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
        }
        agenda
      }
    case 1:
      HStack {
        music
        VStack(alignment: .leading, spacing: 10) {
          Text("Source").bold()
          Picker("", selection: $media.source) {
            ForEach(Player.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }.labelsHidden()
          Toggle("Suivre le titre", isOn: $media.enabled)
          Text(
            "Les commandes pilotent le lecteur actif de macOS. Pour Deezer, le titre vient de l’onglet."
          ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          OutputPicker()
        }.tile()
      }
    case 2: agenda
    case 3: Tray(m: m)
    case 4:
      HStack {
        VStack(spacing: 14) {
          Text(m.finished ? "Terminé" : m.clock.label).font(
            .system(size: 42, weight: .semibold, design: .rounded)
          ).monospacedDigit().foregroundStyle(accent)
          HStack {
            Button(m.clock.end == nil ? "Démarrer" : "Pause") { toggleTimer() }
            Button("Réinitialiser") {
              m.clock = ClockState()
              m.finished = false
            }
          }
          HStack {
            ForEach([5, 15, 25, 50], id: \.self) { n in Button("\(n) min") { m.start(n * 60) } }
          }.controlSize(.small)
        }.tile()
        Tasks(m: m)
      }
    case 5:
      HStack {
        VStack(alignment: .leading) {
          Text("Notes locales").bold()
          TextEditor(text: $note).scrollContentBackground(.hidden)
        }.tile()
        VStack(alignment: .leading) {
          Toggle("Historique du texte copié", isOn: $clips).onChange(of: clips) { _, v in
            if !v { m.clips = [] }
          }
          if clips {
            Button("Effacer") { m.clips = [] }
            ScrollView {
              ForEach(m.clips, id: \.self) { s in
                Button {
                  NSPasteboard.general.clearContents()
                  NSPasteboard.general.setString(s, forType: .string)
                } label: {
                  Text(s).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
              }
            }
          } else {
            Text("Optionnel · 15 extraits en mémoire. Peut inclure des données sensibles.")
              .foregroundStyle(.secondary)
          }
        }.tile()
      }
    case 6: Prompter()
    case 7: Mirror()
    default: settings
    }
  }
  func toggleTimer() {
    if m.clock.end == nil {
      m.start(m.clock.remaining == 0 ? 1500 : m.clock.remaining)
    } else {
      m.clock.end = nil
    }
  }
  var music: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Image(systemName: "waveform").foregroundStyle(accent)
        Text(media.source.rawValue).foregroundStyle(.secondary)
        Spacer()
        icon("arrow.up.right", "Ouvrir le lecteur") { media.source.launch() }
      }
      if media.track.isEmpty && !media.enabled {
        Button("Activer le suivi du titre") { media.enabled = true }
      } else {
        Text(media.track.isEmpty ? media.hint : media.track).font(.headline).lineLimit(2).frame(
          maxWidth: .infinity, alignment: .leading
        ).onTapGesture { m.page = 1 }
      }
      Spacer(minLength: 0)
      HStack(spacing: 16) {
        Spacer()
        icon("backward.fill", "Précédent") { mediaKey(18) }
        icon("playpause.fill", "Lecture / Pause") { mediaKey(16) }.padding(5).background(
          accent, in: Circle()
        ).foregroundStyle(.black)
        icon("forward.fill", "Suivant") { mediaKey(17) }
        Spacer()
      }
    }.tile()
  }
  var agenda: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(
          Date(),
          format: .dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))
        ).bold().foregroundStyle(accent)
        Spacer()
        icon("arrow.up.right", "Calendrier") { NSWorkspace.shared.open(URL(string: "ical://")!) }
      }
      if EKEventStore.authorizationStatus(for: .event) != .fullAccess {
        Button(m.agenda) { m.connect() }
        Text("Comptes configurés dans Calendrier sur ce Mac.").foregroundStyle(.secondary)
      } else if m.events.isEmpty {
        Text(m.agenda)
      } else {
        ScrollView {
          VStack(spacing: 10) {
            ForEach(Array(m.events.enumerated()), id: \.offset) { _, e in
              HStack {
                Capsule().fill(Color(nsColor: e.calendar.color)).frame(width: 3, height: 32)
                VStack(alignment: .leading) {
                  Text(e.title ?? "Événement").bold().lineLimit(1)
                  Text(
                    e.startDate.formatted(
                      date: .abbreviated, time: e.isAllDay ? .omitted : .shortened)
                  ).foregroundStyle(.secondary)
                }
                Spacer()
                if let u = meeting(
                  [e.url?.absoluteString, e.notes, e.location].compactMap { $0 }.joined(
                    separator: " "))
                {
                  Link("Rejoindre", destination: u)
                }
              }
            }
          }
        }
      }
    }.tile()
  }
  var settings: some View {
    HStack {
      VStack(alignment: .leading, spacing: 9) {
        HStack {
          ForEach(colors.indices, id: \.self) { i in
            Button {
              tint = i
            } label: {
              Circle().fill(colors[i]).frame(width: 21, height: 21).overlay {
                if tint == i { Image(systemName: "checkmark").foregroundStyle(.black) }
              }
            }.buttonStyle(.plain)
          }
        }
        Toggle("Survol pour ouvrir", isOn: $hover)
        Toggle("Fond translucide", isOn: $glass)
        Toggle("Ouvrir à la connexion", isOn: $startup).onChange(of: startup) { _, on in
          do {
            if on {
              try SMAppService.mainApp.register()
            } else {
              try SMAppService.mainApp.unregister()
            }
            warning = ""
          } catch { warning = "Vérifie les éléments d’ouverture." }
        }
        Text(warning.isEmpty ? "Titt 0.1.0 · Apple Silicon" : warning).foregroundStyle(.secondary)
        Button("Quitter Titt") { NSApp.terminate(nil) }
      }.tile()
      VStack(alignment: .leading) {
        Text("Onglets visibles").bold()
        LazyVGrid(
          columns: [
            GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading),
          ], spacing: 12
        ) {
          ForEach(1..<8) { i in
            Toggle(
              labels[i],
              isOn: Binding(
                get: { !hidden.contains(String(i)) },
                set: { v in
                  hidden =
                    hidden.replacingOccurrences(of: String(i), with: "") + (v ? "" : String(i))
                }))
          }
        }
      }.tile()
    }
  }
}
struct Tasks: View {
  @ObservedObject var m: Model
  @ViewState var draft = ""
  var body: some View {
    VStack {
      TextField("Nouvelle tâche ↵", text: $draft).textFieldStyle(.plain).padding(7).background(
        .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)
      ).onSubmit {
        if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
          m.tasks.append(draft)
          draft = ""
        }
      }
      ScrollView {
        ForEach(Array(m.tasks.enumerated()), id: \.offset) { i, t in
          HStack {
            icon("circle", "Terminer") { if m.tasks.indices.contains(i) { m.tasks.remove(at: i) } }
            Text(t)
            Spacer()
          }
        }
      }
    }.tile()
  }
}
