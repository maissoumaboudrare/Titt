import EventKit
import SwiftUI

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { hide() }
  var hide: () -> Void = {}
}
final class Delegate: NSObject, NSApplicationDelegate {
  let m = Model()
  var panel: Panel!
  var button: NSStatusItem!

  func applicationWillTerminate(_ note: Notification) {
    m.shell.stop()
    m.persist()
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
    m.resize = { [weak self] in self?.layout() }
    let host = NSHostingView(
      rootView: Root(m: m, media: m.media, activity: m.activity).preferredColorScheme(.dark))
    host.sizingOptions = []
    panel.contentView = host
    button = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    button.button?.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Titt")
    let menu = NSMenu()
    for (label, action) in [
      ("Ouvrir / Replier", #selector(toggle)), ("Réglages", #selector(settings)),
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
    }
    layout()
    panel.orderFrontRegardless()
    if CommandLine.arguments.contains("--verify-launch") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
        guard let screen = self.panel.screen, self.panel.isVisible else { exit(12) }
        self.m.show(true)
        self.panel.contentView?.layoutSubtreeIfNeeded()
        guard abs(self.panel.frame.maxY - screen.frame.maxY) < 2, self.panel.frame.width == 592
        else { exit(13) }
        self.m.show(false)
        guard self.panel.frame.width < 592 else { exit(14) }
        print("Titt · démarrage et géométrie validés")
        exit(0)
      }
      return
    }
    m.reload()
    m.media.refresh()
    Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.m.tick() }
    NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
      [weak self] _ in
      guard let self, self.m.expanded, !self.m.pinned,
        !self.panel.frame.contains(NSEvent.mouseLocation)
      else { return }
      self.m.show(false)
    }
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      if e.window === self?.panel && self?.panel.firstResponder is NSTextView {
        self?.m.pinned = true
      }
      if e.keyCode == 53 {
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
  @objc func layout() {
    let preferred = prefs.string(forKey: "display") ?? ""
    guard
      let screen = NSScreen.screens.first(where: { $0.localizedName == preferred }) ?? NSScreen
        .screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
    else { return }
    m.top = max(28, screen.safeAreaInsets.top)
    if let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
      m.gap = max(170, r.minX - l.maxX)
    } else {
      m.gap = 94
    }
    let w = m.expanded ? 592 : m.gap + 126
    let h = m.top + (m.expanded ? 268 : 4)
    panel.setFrame(
      NSRect(x: screen.frame.midX - w / 2, y: screen.frame.maxY - h, width: w, height: h),
      display: true)
    if !m.expanded { panel.resignKey() }
  }
  @objc func toggle() {
    m.show(!m.expanded)
    m.pinned = m.expanded
  }
  @objc func settings() {
    m.page = 8
    m.show(true)
    m.pinned = true
  }
  @objc func quit() { NSApp.terminate(nil) }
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
    let checkDB = URL(fileURLWithPath: "build/example.sqlite")
    if FileManager.default.fileExists(atPath: checkDB.path) {
      let messages = try readMessages(checkDB)
      precondition(messages.count == 1 && messages[0].body == "bonjour")
      print("Messages fixture OK")
    }
    model.shell.draft = "printf 'test-%d' 42"
    model.shell.run()
    let limit = Date().addingTimeInterval(6)
    while model.shell.process != nil && Date() < limit {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    precondition(model.shell.text.contains("test-42") && model.shell.process == nil)
    model.shell.text = "Saisis une commande zsh. Entrée pour lancer."
    print("Shell OK")
    for n in 0..<100 {
      model.show(true)
      model.page = n % labels.count
      model.show(false)
      precondition(!model.expanded && !model.pinned)
    }
    print("100 model transitions OK")
    model.expanded = true
    for page in labels.indices {
      model.page = page
      let host = NSHostingView(
        rootView: Root(m: model, media: model.media, activity: model.activity).preferredColorScheme(
          .dark))
      host.appearance = NSAppearance(named: .darkAqua)
      host.frame = NSRect(x: 0, y: 0, width: 592, height: 302)
      host.layoutSubtreeIfNeeded()
      print("Layout", page, host.fittingSize)
      if let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(
          to: URL(fileURLWithPath: "build/view-\(page).png"))
      }
    }
    exit(0)
  }
#endif
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
