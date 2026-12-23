import EventKit
import IOKit.ps
import SwiftUI
import UserNotifications

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { hide() }
  var hide: () -> Void = {}
}
final class Delegate: NSObject, NSApplicationDelegate {
  let m = Model()
  var panel: Panel!
  var shelf: Panel?
  var button: NSStatusItem!
  var windows = [String: NSWindow]()
  var handlesByScreen = [NSScreen: Panel]()
  weak var targetScreen: NSScreen?
  var lastDisplay = ""
  var pendingResize: DispatchWorkItem?
  var powerSource: CFRunLoopSource?
  lazy var keys = GlobalKeys { [weak self] key in
    guard let self, self.panel.attachedSheet == nil else { return }
    if key == 14 {
      self.toggleShelf()
      return
    }
    if key == 0 {
      self.toggle()
    } else {
      self.m.page = key - 1
      self.m.show(true)
      self.m.pinned = true
      self.panel.makeKey()
    }
  }

  func applicationWillTerminate(_ note: Notification) {
    if let powerSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), powerSource, .commonModes) }
    m.shell.stop()
    saveLocal(SessionState(clock: m.clock, cycle: m.cycle), "timerSession")
  }
  func applicationDidFinishLaunching(_ note: Notification) {
    panel = Panel(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    panel.appearance = NSAppearance(named: .darkAqua)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    panel.hide = { [weak self] in self?.m.show(false) }
    m.openShelf = { [weak self] in self?.toggleShelf() }
    m.resize = { [weak self] in self?.layout() }
    m.preferences = { [weak self] section in self?.showSettings(section) }
    m.openEditor = { [weak self] prompter in self?.edit(prompter) }
    m.refreshKeys = { [weak self] in
      guard let self else { return }
      self.m.keyStatus = self.keys.configure(prefs.bool(forKey: "hotkeys"))
    }
    let host = NSHostingView(
      rootView: Root(m: m, media: m.media, activity: m.activity).preferredColorScheme(.dark))
    host.sizingOptions = []
    panel.contentView = host
    button = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    button.button?.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Titt")
    let menu = NSMenu()
    for (label, action) in [
      ("Ouvrir / Replier", #selector(toggle)), ("Presse-papiers", #selector(toggleShelf)),
      ("Réglages", #selector(settings)),
      ("Quitter Titt", #selector(quit)),
    ] {
      let item = menu.addItem(withTitle: label, action: action, keyEquivalent: "")
      item.target = self
    }
    button.menu = menu
    NotificationCenter.default.addObserver(
      self, selector: #selector(layout), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
    NotificationCenter.default.addObserver(
      forName: .EKEventStoreChanged, object: m.store, queue: .main
    ) { [weak self] _ in self?.m.reload() }
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.layout()
      self?.m.reload()
      if !testing {
        self?.m.tick()
        self?.m.media.retry()
      }
    }
    layout()
    panel.orderFrontRegardless()
    if CommandLine.arguments.contains("--verify-launch") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
        guard let screen = self.panel.screen, self.panel.isVisible else { exit(12) }
        self.m.show(true)
        self.panel.contentView?.layoutSubtreeIfNeeded()
        guard abs(self.panel.frame.maxY - screen.frame.maxY) < 2,
          abs(self.panel.frame.width - self.m.panelSize.width) < 2
        else { exit(13) }
        self.m.show(false)
        guard self.panel.frame.width < self.m.panelSize.width else { exit(14) }
        print("Titt · démarrage et géométrie validés")
        exit(0)
      }
      return
    }
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(sessionEvent(_:)), name: statusEvent, object: nil)
    m.refreshKeys()
    powerSource = IOPSNotificationCreateRunLoopSource(
      { pointer in
        guard let pointer else { return }
        let model = Unmanaged<Model>.fromOpaque(pointer).takeUnretainedValue()
        model.updatePower()
      }, Unmanaged.passUnretained(m).toOpaque())?.takeRetainedValue()
    if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }
    m.reload()
    m.media.refresh()
    Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.m.tick() }
      .tolerance = 0.15
    NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
      [weak self] _ in
      guard let self, self.m.expanded, !self.m.pinned,
        !self.panel.frame.contains(NSEvent.mouseLocation)
      else { return }
      self.m.show(false)
    }
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      if let shelf = self?.shelf, e.window === shelf, e.keyCode == 53 {
        shelf.hide()
        return nil
      }
      if e.window === self?.panel && self?.panel.firstResponder is NSTextView {
        self?.m.pinned = true
      }
      if e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        && e.charactersIgnoringModifiers == ","
      {
        self?.settings()
        return nil
      }
      if e.keyCode == 53 && e.window === self?.panel && self?.panel.attachedSheet == nil {
        self?.m.show(false)
        return nil
      }
      if e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
        let key = e.charactersIgnoringModifiers,
        let s = ["v": "paste:", "c": "copy:", "a": "selectAll:", "x": "cut:", "z": "undo:"][key],
        NSApp.sendAction(NSSelectorFromString(s), to: nil, from: nil)
      {
        return nil
      }
      return e
    }
  }
  @objc func toggle() {
    guard panel.attachedSheet == nil else { return }
    m.show(!m.expanded)
    m.pinned = m.expanded
  }
  @objc func settings() {
    showSettings(0)
  }
  @objc func quit() { NSApp.terminate(nil) }
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--status" {
  sendAgentStatus(CommandLine.arguments[2])
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--permission" {
  handleHook(CommandLine.arguments[2])
}
#if !DEBUG
  if CGSessionCopyCurrentDictionary() == nil {
    fputs("Titt nécessite une session graphique macOS active.\n", stderr)
    exit(11)
  }
#endif
let app = NSApplication.shared
#if DEBUG
  if CommandLine.arguments.contains("--smoke") {
    let model = Model()
    var state = Playback(
      title: "Test", album: "Exemple", elapsed: 100, duration: 90, volume: 2, seekable: true,
      artwork: "https://cdn.dzcdn.net/a.jpg")
    state.sanitize()
    precondition(state.elapsed == 90 && state.volume == nil && state.artworkURL != nil)
    state.artwork = "https://cdn.dzcdn.net.invalid/a.jpg"
    state.duration = .nan
    state.sanitize()
    precondition(state.duration == nil && !state.seekable && state.artworkURL == nil)
    precondition(
      PlaylistEntry.parse("https://www.deezer.com/fr/playlist/993?x=1", name: "Exemple")?.id
        == "993")
    for url in [
      "https://www.deezer.com.invalid/playlist/1", "https://www.deezer.com/playlist/a",
      "http://deezer.com/playlist/22", "https://a@deezer.com/playlist/1",
    ] {
      precondition(PlaylistEntry.parse(url, name: "") == nil)
    }
    precondition(!model.media.can(.seek(.nan)))
    let decoded = try JSONSerialization.jsonObject(with: Data(agentDecision(false).utf8))
    precondition(decoded is [String: Any])
    let now = Date()
    for _ in 0..<10000 { model.advance(now) }
    print("10 000 passages au repos", Date().timeIntervalSince(now), "s")
    print("Contrôles musique, playlists et entrée invalide OK")
    let checkDB = URL(fileURLWithPath: "build/example.sqlite")
    if FileManager.default.fileExists(atPath: checkDB.path) {
      let messages = try readMessages(checkDB)
      precondition(messages.count == 1 && messages[0].body == "bonjour")
      print("Messages fixture OK")
    }
    model.shell.draft = "printf 'test-%d' 42"
    model.shell.run()
    let limit = Date().addingTimeInterval(6)
    while !model.shell.text.contains("test-42") && Date() < limit {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    precondition(model.shell.text.contains("test-42"))
    model.shell.stop()
    while model.shell.running && Date() < limit {
      RunLoop.main.run(until: Date().addingTimeInterval(0.03))
    }
    precondition(!model.shell.running)
    model.shell.clear()
    print("Shell OK")
    for n in 0..<100 {
      model.show(true)
      model.page = n % labels.count
      model.show(false)
      precondition(!model.expanded && !model.pinned)
    }
    print("100 model transitions OK")
    func snapshot<V: View>(_ view: V, _ size: CGSize, _ name: String) throws {
      let host = NSHostingView(rootView: view.preferredColorScheme(.dark))
      host.appearance = NSAppearance(named: .darkAqua)
      host.sizingOptions = []
      host.frame = NSRect(origin: .zero, size: size)
      host.layoutSubtreeIfNeeded()
      guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
        fatalError("Bitmap absent")
      }
      host.cacheDisplay(in: host.bounds, to: bitmap)
      guard let png = bitmap.representation(using: .png, properties: [:]), png.count > 500 else {
        fatalError("Rendu vide")
      }
      try png.write(to: URL(fileURLWithPath: "build/\(name).png"))
      print(name, host.bounds.size)
    }
    func render(_ name: String, _ size: CGSize) throws {
      try snapshot(Root(m: model, media: model.media, activity: model.activity), size, name)
    }
    try render("compact", CGSize(width: model.gap + 158, height: model.top + 4))
    model.expanded = true
    for page in labels.indices {
      model.page = page
      model.panelSize = workspaceSize(page, model.top)
      try render("view-\(page)", model.panelSize)
    }
    model.page = 1
    model.musicDetail = .options
    model.panelSize = workspaceSize(1, model.top, detail: .options)
    try render("music-expanded", model.panelSize)
    let demo = Playback(
      title: "Marée haute", artist: "Les Saisons", album: "Matin clair", key: "test", playing: true,
      elapsed: 104, duration: 236, volume: 0.5, seekable: true, previous: true, next: true,
      toggle: true, lyric: "Une voile au loin", lyrics: true, queue: true, favorite: true,
      shuffle: true, shuffled: true, repeatAvailable: true, previousLine: "Le sable garde nos pas",
      nextLine: "Et le jour qui revient",
      entries: [
        QueueEntry(name: "Sur les quais", artist: "Les Saisons", token: "1:2"),
        QueueEntry(name: "Le large", artist: "Les Saisons", token: nil),
      ])
    model.media.simulate(demo)
    let sample = model.media.sampledAt
    precondition(model.media.position(at: sample.addingTimeInterval(3)) == 107)
    precondition(model.media.position(at: sample.addingTimeInterval(50)) == 111)
    for (detail, name) in [
      (MusicDetail.none, "playing"), (.lyrics, "lyrics"), (.queue, "queue"),
      (.playlists, "library"),
    ] {
      model.musicDetail = detail
      model.panelSize = workspaceSize(1, model.top, detail: detail)
      try render("music-" + name, model.panelSize)
    }
    model.media.clear()
    try snapshot(
      FileDestinations(selected: .airDrop, temporary: false).preferredColorScheme(.dark).padding(18)
        .background(.black), CGSize(width: 660, height: 210), "drop-zones")
    for player in [Player.chrome, .safari, .music] {
      let code = player.web ? player.browserScript : player.nativeSnapshotScript
      try code.write(toFile: "build/\(player.id!).applescript", atomically: true, encoding: .utf8)
    }
    try snapshot(
      WidgetComposer(
        layout: WidgetLayout([1, 7, 6, 3], ""), split: .constant(0.5), save: { _ in }, done: {}
      ).padding(10).background(.black), CGSize(width: 650, height: 140), "widgets")
    try snapshot(ClipShelf(model: model, close: {}), CGSize(width: 860, height: 214), "shelf")
    try snapshot(NotesWindow(model: model), CGSize(width: 740, height: 490), "notes-library")
    for i in sections.indices {
      try snapshot(
        Preferences(m: model, media: model.media, selection: i), CGSize(width: 830, height: 630),
        "settings-\(i)")
    }
    for i in [2, 3, 4, 5, 12] {
      model.page = i
      model.panelSize = CGSize(width: 680, height: 328)
      try render("minimum-\(i)", model.panelSize)
    }
    exit(0)
  }
#endif
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
