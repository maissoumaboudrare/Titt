import EventKit
import SwiftUI
import UniformTypeIdentifiers

typealias ViewState<T> = SwiftUI.State<T>

let labels = [
  "Accueil", "Musique", "Agenda", "Fichiers", "Focus", "Notes", "Prompteur", "Miroir", "Réglages",
  "Activités", "Terminal", "Messages", "Agents",
]
let symbols = [
  "square.grid.2x2.fill", "music.note", "calendar", "tray.fill", "timer", "note.text",
  "text.alignleft", "camera.fill", "slider.horizontal.3", "bolt.fill", "terminal", "message.fill",
  "sparkles",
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
  @ObservedObject var activity: Activity
  @AppStorage("display") var display = ""
  @AppStorage("order") var order = ""
  @AppStorage("left") var left = 1
  @AppStorage("right") var right = 7

  @ViewState var dragging: Int?
  var arranged: [Int] { tabOrder(order, count: labels.count) }
  func hiddenTab(_ i: Int) -> Bool { hidden.split(separator: ",").contains(Substring(String(i))) }
  func rearrange(_ target: Int) {
    guard let i = dragging, let src = arranged.firstIndex(of: i),
      let dst = arranged.firstIndex(of: target), i != target
    else { return }
    var list = arranged
    list.remove(at: src)
    list.insert(i, at: dst)
    order = list.map(String.init).joined(separator: ",")
    dragging = nil
  }
  @ViewState private var pending: DispatchWorkItem?
  @ViewState private var target: FileTarget?
  @ViewState private var returnPage: Int?
  var drop: Bool { target != nil }
  @AppStorage("hover") var hover = true
  @AppStorage("glass") var glass = false
  @AppStorage("tint") var tint = 0
  @AppStorage("clips") var clips = false
  @AppStorage("note") var note = ""
  @AppStorage("hidden") var hidden = ""
  @AppStorage("third") var third = 6
  @AppStorage("fourth") var fourth = 3
  @AppStorage("split") var split = 0.50
  @AppStorage("widgetSizes") var widgetSizes = ""
  @ViewState private var editingWidgets = false
  @AppStorage("gestures") var gestures = true
  @AppStorage("openDelay") var openDelay = 0.18
  @AppStorage("closeDelay") var closeDelay = 0.52
  @AppStorage("trayTab") var trayTab = 0
  @ViewState var search = ""
  @ViewState var hovering = false
  @Namespace private var navigation
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  var accent: Color { colors.indices.contains(tint) ? colors[tint] : colors[0] }
  var motion: Animation? {
    reduceMotion || testing ? nil : .spring(response: 0.36, dampingFraction: 0.83)
  }
  var body: some View {
    VStack(spacing: 9) {
      VStack(spacing: 0) {
        header
        if m.expanded {
          Group {
            if let target {
              FileDestinations(selected: target, temporary: trayTab == 1)
            } else {
              content.id(m.page).onDisappear { media.adjusting = false }
            }
          }.animation(motion, value: target)
            .padding(.horizontal, 32).padding(.bottom, m.page == 0 ? 17 : 13)
            .frame(width: m.panelSize.width, height: max(0, m.panelSize.height - m.top - 52))
            .transition(
              reduceMotion
                ? .identity
                : .opacity.combined(
                  with: .modifier(active: RevealBlur(radius: 5), identity: RevealBlur(radius: 0))
                ).combined(with: .scale(scale: 0.96, anchor: .top)))
        }
      }
      .frame(
        width: m.expanded ? m.panelSize.width : m.gap + (m.peeking ? 196 : 158),
        height: m.expanded ? m.panelSize.height - 48 : m.top + (m.peeking ? 10 : 4), alignment: .top
      )
      .background { PanelSurface(expanded: m.expanded) }
      .clipShape(NotchShape(radius: m.expanded ? 35 : 13))
      .overlay { if drop { NotchShape(radius: 30).stroke(.blue, lineWidth: 3) } }
      if m.expanded {
        navigator.transition(.opacity.combined(with: .scale(scale: 0.86, anchor: .top)))
      }
    }
    .font(.system(size: 13)).foregroundStyle(.white).tint(accent)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .animation(motion, value: m.expanded).animation(motion, value: m.page)
    .animation(motion, value: m.panelSize)
    .animation(motion, value: m.peeking)
    .animation(motion, value: m.musicDetail)
    .onChange(of: m.page) { editingWidgets = false }
    .onChange(of: m.expanded) { if !m.expanded { editingWidgets = false } }
    .onHover { inside in
      guard !testing else { return }
      hovering = inside
      if !m.expanded { m.peeking = inside && !reduceMotion }
      pending?.cancel()
      if inside && !hover || !inside && m.pinned { return }
      let work = DispatchWorkItem {
        guard hovering == inside else { return }
        if inside && !m.expanded { m.show(true) }
        if !inside && !m.pinned && !drop && !media.adjusting && m.expanded { m.show(false) }
      }
      pending = work
      DispatchQueue.main.asyncAfter(
        deadline: .now() + (inside ? openDelay : closeDelay), execute: work)
    }
    .onDrop(
      of: [UTType.fileURL],
      delegate: NotchFileDrop(m: m, target: $target, returnPage: $returnPage, tab: $trayTab)
    )
    .environment(\.colorScheme, .dark)
    .contextMenu {
      Button("Modifier les widgets…") { editWidgets() }
      Button("Réglages…") { m.preferences(0) }
      Button("Quitter Titt") { NSApp.terminate(nil) }
    }
  }
  func editWidgets() {
    m.page = 0
    m.show(true)
    m.pinned = true
    DispatchQueue.main.async { editingWidgets = true }
  }
  var header: some View {
    HStack(spacing: 0) {
      if m.expanded {
        icon("gearshape", "Réglages") { m.preferences(0) }.foregroundStyle(.secondary)
        if m.page == 0 {
          icon(
            editingWidgets ? "checkmark.circle.fill" : "square.grid.2x2",
            editingWidgets ? "Terminer" : "Modifier les widgets"
          ) {
            if editingWidgets { editingWidgets = false } else { editWidgets() }
          }.foregroundStyle(editingWidgets ? accent : .secondary)
        }
        if m.page == 1 {
          icon(
            m.musicDetail != .none ? "sidebar.right" : "slider.horizontal.3",
            "Lecteurs et playlists"
          ) {
            m.musicDetail = m.musicDetail == .none ? .options : .none
          }
        }
        Spacer()
        icon(m.pinned ? "pin.fill" : "pin", "Épingler") { m.pinned.toggle() }.foregroundStyle(
          m.pinned ? accent : .secondary)
        icon("chevron.up", "Replier") { m.show(false) }
      } else {
        Group {
          if let n = activity.current {
            Text(n.text).lineLimit(1).font(.caption2).help(n.text)
          } else if !media.track.isEmpty {
            Cover(url: media.playback.artworkURL, size: m.peeking ? 28 : 22).help(media.track)
          } else {
            Image(systemName: "eye.fill").foregroundStyle(accent)
          }
        }.frame(width: m.peeking ? 82 : 64)
        Spacer(minLength: m.gap)
        Group {
          if m.finished || m.clock.end != nil {
            Text(m.finished ? "Fin" : m.clock.label).foregroundStyle(.orange)
          } else if let alarm = m.alarms.min(by: { $0.end < $1.end }) {
            Text(alarm.end, style: .timer)
          } else if !media.track.isEmpty {
            PlayingMark(playing: media.playback.playing == true)
          } else {
            Text(m.charge)
          }
        }.monospacedDigit().frame(width: m.peeking ? 82 : 64)
      }
    }.padding(.horizontal, m.expanded ? 36 : 14).frame(height: m.top + (m.peeking ? 10 : 4))
      .contentShape(Rectangle())
      .onTapGesture {
        if !m.expanded {
          if let n = activity.current { m.page = n.page }
          m.show(true)
          m.pinned = true
        }
      }
      .gesture(
        DragGesture(minimumDistance: 16).onEnded { v in
          guard gestures else { return }
          if abs(v.translation.width) > abs(v.translation.height) {
            media.perform(v.translation.width > 0 ? .previous : .next)
          } else {
            m.show(v.translation.height > 0)
          }
        })
  }
  var navigator: some View {
    let visible = arranged.filter { !hiddenTab($0) || $0 == 0 || $0 == 8 }
    let primary = visible.filter { [0, 1, 2, 3, 6, 12, m.page].contains($0) }
    return HStack(spacing: 4) {
      ForEach(primary, id: \.self) { i in
        Button {
          m.page = i
        } label: {
          HStack(spacing: 5) {
            Image(systemName: symbols[i]).font(.system(size: 12, weight: .medium))
            if m.page == i {
              Text(labels[i]).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            }
          }.padding(.horizontal, m.page == i ? 10 : 6).frame(minWidth: 26, minHeight: 26)
            .background {
              if m.page == i {
                Capsule().fill(.white.opacity(0.17)).matchedGeometryEffect(
                  id: "tab", in: navigation)
              }
            }
            .foregroundStyle(m.page == i ? .white : .white.opacity(0.61)).contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityLabel(labels[i]).help(labels[i])
          .onDrag {
            dragging = i
            return NSItemProvider(object: ("Titt-tab-" + String(i)) as NSString)
          }
          .onDrop(of: [UTType.text], isTargeted: nil) { _ in
            guard dragging != nil else { return false }
            rearrange(i)
            return true
          }
      }
      Menu {
        ForEach(visible.filter { !primary.contains($0) }, id: \.self) { i in
          Button {
            m.page = i
          } label: {
            Label(labels[i], systemImage: symbols[i])
          }
        }
        Divider()
        Button("Modifier les widgets…") { editWidgets() }
      } label: {
        Image(systemName: "ellipsis").frame(width: 26, height: 24).contentShape(Rectangle())
      }
      .menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().help("Autres panneaux")
    }.padding(4).background(.black.opacity(glass ? 0.72 : 1), in: Capsule())
      .overlay(Capsule().stroke(.white.opacity(0.12), lineWidth: 1)).shadow(
        color: .black.opacity(0.20), radius: 5, y: 2
      )
      .fixedSize()
  }
  @ViewBuilder var home: some View {
    let layout = WidgetLayout([left, right, third, fourth], widgetSizes)
    if editingWidgets {
      WidgetComposer(layout: layout, split: $split) { updated in
        left = updated.columns[0]
        right = updated.columns[1]
        third = updated.columns[2]
        fourth = updated.columns[3]
        widgetSizes = updated.serialized
        m.resize()
      } done: {
        editingWidgets = false
      }
    } else {
      GeometryReader { geo in
        let widths = layout.widths(geo.size.width, split: split)
        HStack(spacing: 0) {
          if widths.isEmpty {
            Button("Choisir mes widgets") { editWidgets() }.frame(
              maxWidth: .infinity, maxHeight: .infinity)
          }
          ForEach(Array(layout.visible.enumerated()), id: \.element) { index, slot in
            homeWidget(layout.columns[slot]).padding(.horizontal, 10)
              .frame(width: max(1, widths[index]), height: geo.size.height).clipped()
            if index != widths.count - 1 { Divider().frame(width: 1).padding(.vertical, 8) }
          }
        }
      }
    }
  }
  @ViewBuilder var content: some View {
    switch m.page {
    case 0: home
    case 1:
      MusicWorkspace(media: media, detail: $m.musicDetail)
    case 9: Activities(activity: activity)
    case 10: Console(shell: m.shell)
    case 11: Conversations()
    case 12: AgentSetup(activity: activity)
    case 2: agenda
    case 3: Tray(m: m)
    case 4: FocusView(m: m, toggle: toggleTimer)
    case 5:
      HStack {
        VStack(alignment: .leading) {
          HStack {
            Text("Notes locales").bold()
            Spacer()
            icon("arrow.up.left.and.arrow.down.right", "Éditeur") { m.openEditor(false) }
          }
          TextEditor(text: $note).scrollContentBackground(.hidden)
        }.tile()
        VStack(alignment: .leading) {
          Toggle("Historique du texte copié", isOn: $clips).onChange(of: clips) { _, v in
            if !v { m.clips = [] }
          }
          if clips {
            HStack {
              TextField("Rechercher", text: $search)
              icon("rectangle.bottomthird.inset.filled", "Ouvrir en bas de l’écran") {
                m.openShelf()
              }
              Button("Effacer") { m.clips = [] }
            }
            ScrollView {
              ForEach(
                m.clips.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) },
                id: \.self
              ) { s in
                Button {
                  NSPasteboard.general.clearContents()
                  NSPasteboard.general.setString(s, forType: .string)
                } label: {
                  Text(s).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
              }
            }
          } else {
            Text("Optionnel · 50 extraits en mémoire. Peut inclure des données sensibles.")
              .foregroundStyle(.secondary)
          }
        }.tile()
      }
    case 6: Prompter { m.openEditor(true) }
    case 7: Mirror()
    default: settings
    }
  }
  @ViewBuilder func homeWidget(_ index: Int) -> some View {
    switch index {
    case 2: agenda
    case 3: Tasks(m: m, compact: true)
    case 4:
      VStack(alignment: .leading) {
        Text("Notes").bold()
        TextEditor(text: $note).scrollContentBackground(.hidden)
      }.tile()
    case 5:
      VStack(alignment: .leading) {
        Button("Ouvrir la poche") { m.page = 3 }
        ScrollView {
          ForEach(m.files, id: \.self) { path in
            Button(URL(fileURLWithPath: path).lastPathComponent) {
              NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            }.lineLimit(1)
          }
        }
      }.tile()
    case 6: DialTimer(m: m, toggle: toggleTimer)
    case 7: Meters(battery: m.power?.percent)
    case 8: LocalShortcuts()
    default: HomeMusic(media: media) { m.page = 1 }
    }
  }
  func toggleTimer() {
    if m.clock.end == nil {
      m.start(m.clock.remaining == 0 ? 1500 : m.clock.remaining)
    } else {
      m.advance(Date())
      m.clock.end = nil
      m.persist()
    }
  }
  var agenda: some View { AgendaView(m: m, compact: m.page != 2) }
  var settings: some View {
    HStack {
      VStack(alignment: .leading, spacing: 12) {
        Text("Titt").font(.title2.bold())
        Toggle("Ouvrir au survol", isOn: $hover)
        Toggle("Liquid Glass", isOn: $glass)
        Button("Tous les réglages…") { m.preferences(0) }
        Button("Modifier les widgets…") { editWidgets() }
      }.tile()
      LocalShortcuts()
    }
  }
}
struct Tasks: View {
  @ObservedObject var m: Model
  var compact = false
  @ViewState var draft = ""
  var body: some View {
    VStack {
      HStack {
        Text("À faire").bold()
        Spacer()
        Menu("✓ \(m.completed.count)") {
          ForEach(Array(m.completed.enumerated()), id: \.offset) { i, item in
            Button("Rétablir · " + item) {
              if m.completed.indices.contains(i) { m.tasks.append(m.completed.remove(at: i)) }
            }
          }
          Divider()
          Button("Effacer l’historique") { m.completed = [] }
        }.fixedSize().disabled(m.completed.isEmpty)
      }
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
            icon("circle", "Terminer") {
              if m.tasks.indices.contains(i) { m.completed.insert(m.tasks.remove(at: i), at: 0) }
            }
            Text(t).lineLimit(3)
            Spacer()
            if i > 0 {
              icon("arrow.up.to.line", "En priorité") {
                if m.tasks.indices.contains(i) {
                  let t = m.tasks.remove(at: i)
                  m.tasks.insert(t, at: 0)
                }
              }
            }
          }
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .padding(compact ? 4 : 14).background(
        .white.opacity(compact ? 0 : 0.075), in: RoundedRectangle(cornerRadius: 17))
  }
}
