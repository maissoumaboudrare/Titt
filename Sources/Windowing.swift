import Carbon.HIToolbox
import SwiftUI

final class GlobalKeys {
  private var handler: EventHandlerRef?
  private var refs = [EventHotKeyRef]()
  private var action: (Int) -> Void
  init(_ action: @escaping (Int) -> Void) {
    self.action = action
    var event = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, data in
        guard let data, let event else { return OSStatus(eventNotHandledErr) }
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
          id.signature == 0x5449_5454
        else { return OSStatus(eventNotHandledErr) }
        Unmanaged<GlobalKeys>.fromOpaque(data).takeUnretainedValue().action(Int(id.id))
        return noErr
      }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
  }
  func configure(_ active: Bool) -> String {
    refs.forEach { UnregisterEventHotKey($0) }
    refs.removeAll()
    guard active else { return "" }
    let codes = [
      kVK_ANSI_T, kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6,
      kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9, kVK_ANSI_0, kVK_ANSI_K, kVK_ANSI_M, kVK_ANSI_A,
      kVK_ANSI_V,
    ]
    var unavailable = [String]()
    for (i, key) in codes.enumerated() {
      var ref: EventHotKeyRef?
      let id = EventHotKeyID(signature: 0x5449_5454, id: UInt32(i))
      if handler != nil,
        RegisterEventHotKey(
          UInt32(key), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
          == noErr, let ref
      {
        refs.append(ref)
      } else {
        unavailable.append(String(Array("T1234567890KMAV")[i]))
      }
    }
    return unavailable.isEmpty
      ? "Raccourcis actifs" : "Indisponibles · " + unavailable.joined(separator: ", ")
  }
  deinit {
    _ = configure(false)
    if let handler { RemoveEventHandler(handler) }
  }
}

struct SecondaryHandle: View {
  let open: () -> Void
  @AppStorage("hover") var hover = true
  var body: some View {
    HStack {
      Image(systemName: "eye.fill")
      Spacer()
      Image(systemName: "chevron.down")
    }.foregroundStyle(.white).padding(.horizontal, 27).frame(maxHeight: .infinity)
      .background(.black, in: NotchShape(radius: 13)).contentShape(Rectangle())
      .onTapGesture(perform: open).onHover { if $0 && hover { open() } }
  }
}
func workspaceSize(_ page: Int, _ top: CGFloat, detail: MusicDetail = .none) -> CGSize {
  let width = min(980, max(680, prefs.object(forKey: "width") as? Double ?? 720))
  let depth = min(540, max(300, prefs.object(forKey: "depth") as? Double ?? 314))
  if page == 0 {
    let count = [("left", 1), ("right", 7), ("third", 6), ("fourth", 3)].filter {
      (prefs.object(forKey: $0.0) as? Int ?? $0.1) != 0
    }.count
    return CGSize(width: max(width, Double(count) * 259 + 64), height: top + max(208, depth - 106))
  }
  if page == 1 {
    switch detail {
    case .none: return CGSize(width: 458, height: top + max(215, depth - 99))
    case .queue, .lyrics: return CGSize(width: 725, height: top + max(215, depth - 99))
    case .options: return CGSize(width: max(750, width), height: top + depth)
    case .playlists: return CGSize(width: max(835, width), height: top + depth)
    }
  }
  if page == 2 { return CGSize(width: max(845, width), height: top + max(328, depth)) }
  return CGSize(width: width, height: top + depth)
}

extension Delegate {
  func openWindow(_ name: String, _ view: some View, size: CGSize) {
    let win: NSWindow
    if let previous = windows[name] {
      win = previous
    } else {
      win = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered,
        defer: false)
      win.isReleasedWhenClosed = false
      win.title = name
      win.center()
      win.setFrameAutosaveName(name)
      windows[name] = win
    }
    win.contentView = NSHostingView(
      rootView: view.environment(\.locale, Locale(identifier: "fr_FR")))
    win.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func showSettings(_ section: Int) {
    openWindow(
      "Réglages de Titt", Preferences(m: m, media: m.media, selection: section),
      size: CGSize(width: 830, height: 630))
  }
  func edit(_ prompter: Bool) {
    if !prompter {
      openWindow("Notes · Titt", NotesWindow(model: m), size: CGSize(width: 740, height: 490))
      return
    }
    openWindow(
      prompter ? "Scripts · Titt" : "Notes · Titt", LargeEditor(prompter: prompter),
      size: CGSize(width: 640, height: 490))
  }
  func handles(_ primary: NSScreen) {
    let others =
      prefs.bool(forKey: "allScreens") && !testing ? NSScreen.screens.filter { $0 != primary } : []
    for key in Array(handlesByScreen.keys) where !others.contains(key) {
      handlesByScreen.removeValue(forKey: key)?.orderOut(nil)
    }
    for screen in others {
      let handle =
        handlesByScreen[screen]
        ?? Panel(
          contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
          defer: false)
      if handlesByScreen[screen] == nil {
        handle.isOpaque = false
        handle.backgroundColor = .clear
        handle.hasShadow = false
        handle.hidesOnDeactivate = false
        handle.level = panel.level
        handle.collectionBehavior = panel.collectionBehavior
        let host = NSHostingView(
          rootView: SecondaryHandle { [weak self, weak screen] in
            guard let self, let screen, self.panel.attachedSheet == nil else { return }
            self.targetScreen = screen
            self.m.show(true)
          })
        host.sizingOptions = []
        handle.contentView = host
        handlesByScreen[screen] = handle
      }
      handle.setFrame(geometry(screen).frame(false), display: true)
      handle.orderFrontRegardless()
    }
  }
  func geometry(_ screen: NSScreen) -> NotchGeometry {
    let gap: CGFloat?
    if let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
      gap = r.minX - l.maxX
    } else {
      gap = nil
    }
    return NotchGeometry(
      screen: screen.frame, gap: gap, safe: screen.safeAreaInsets.top, width: 720, depth: 314)
  }
  @objc func layout() {
    guard panel != nil else { return }
    let preference = prefs.string(forKey: "display") ?? ""
    if preference != lastDisplay || !prefs.bool(forKey: "allScreens") {
      targetScreen = nil
      lastDisplay = preference
    }
    guard
      let screen = NSScreen.screens.first(where: { $0 == targetScreen })
        ?? NSScreen.screens.first(where: { $0.localizedName == preference })
        ?? NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
    else { return }
    let geo = geometry(screen)
    if m.top != geo.top { m.top = geo.top }
    if m.gap != geo.gap { m.gap = geo.gap }
    var wanted = workspaceSize(m.page, m.top, detail: m.musicDetail)
    wanted.width = min(wanted.width, screen.frame.width)
    wanted.height = min(wanted.height, screen.frame.height)
    if m.panelSize != wanted { m.panelSize = wanted }
    let frame =
      m.expanded
      ? NSRect(
        x: screen.frame.midX - wanted.width / 2, y: screen.frame.maxY - wanted.height,
        width: wanted.width, height: wanted.height) : geo.frame(false, peeking: m.peeking)
    pendingResize?.cancel()
    if !testing && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
      && panel.screen == screen && panel.isVisible
      && (panel.frame.width > frame.width || panel.frame.height > frame.height)
    {
      panel.setFrame(panel.frame.union(frame), display: true)
      let work = DispatchWorkItem { [weak self] in self?.panel.setFrame(frame, display: true) }
      pendingResize = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.38, execute: work)
    } else {
      panel.setFrame(frame, display: true)
    }
    if !m.expanded { panel.resignKey() }
    handles(screen)
  }
}
