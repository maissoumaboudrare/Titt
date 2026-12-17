import AppKit

enum Player: String, CaseIterable {
  case chrome = "Deezer · Chrome"
  case safari = "Deezer · Safari"
  case music = "Musique"
  case spotify = "Spotify"
  var app: String {
    switch self {
    case .chrome: return "Google Chrome"
    case .safari: return "Safari"
    case .music: return "Music"
    case .spotify: return "Spotify"
    }
  }
  var id: String {
    switch self {
    case .chrome: return "com.google.Chrome"
    case .safari: return "com.apple.Safari"
    case .music: return "com.apple.Music"
    case .spotify: return "com.spotify.client"
    }
  }
  var web: Bool { self == .chrome || self == .safari }
  var script: String {
    if !web {
      return """
        tell application "\(app)"
        if player state is stopped then return ""
        return (name of current track) & "  ·  " & (artist of current track)
        end tell
        """
    }
    return """
      tell application "\(app)"
      repeat with w in windows
      repeat with t in tabs of w
      set addr to URL of t
      if addr starts with "https://www.deezer.com/" or addr starts with "https://deezer.com/" then return \(self == .chrome ? "title":"name") of t
      end repeat
      end repeat
      return ""
      end tell
      """
  }
  func launch() {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
      NSSound.beep()
      return
    }
    if web {
      NSWorkspace.shared.open(
        [URL(string: "https://www.deezer.com/")!], withApplicationAt: url,
        configuration: NSWorkspace.OpenConfiguration())
    } else {
      NSWorkspace.shared.open(url)
    }
  }
}
func mediaKey(_ key: Int) {
  for phase in [0xa, 0xb] {
    NSEvent.otherEvent(
      with: .systemDefined, location: .zero,
      modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(phase << 8)),
      timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil, subtype: 8,
      data1: (key << 16) | (phase << 8), data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
  }
}
final class Media: ObservableObject {
  @Published var track = ""
  @Published var hint = "Active le suivi du titre"
  @Published var source =
    Player(rawValue: UserDefaults.standard.string(forKey: "source") ?? "") ?? .chrome
  {
    didSet {
      UserDefaults.standard.set(source.rawValue, forKey: "source")
      track = ""
      refresh()
    }
  }
  @Published var enabled = UserDefaults.standard.bool(forKey: "follow") {
    didSet {
      UserDefaults.standard.set(enabled, forKey: "follow")
      track = ""
      refresh()
    }
  }
  private var busy = false
  func refresh() {
    guard enabled else {
      hint = "Active le suivi du titre"
      return
    }
    guard !busy else { return }
    let p = source
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: p.id).isEmpty else {
      track = ""
      hint = "Ouvre le lecteur"
      return
    }
    busy = true
    DispatchQueue.global(qos: .utility).async {
      let proc = Process()
      let pipe = Pipe()
      proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
      proc.arguments = ["-e", p.script]
      proc.standardOutput = pipe
      proc.standardError = FileHandle.nullDevice
      var title = ""
      var ok = false
      do {
        try proc.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + 12) {
          if proc.isRunning { proc.terminate() }
        }
        title = cleanTitle(
          String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
        proc.waitUntilExit()
        ok = proc.terminationStatus == 0
      } catch {}
      DispatchQueue.main.async { [title, ok] in
        self.busy = false
        guard self.enabled, self.source == p else { return }
        self.track = title
        self.hint = ok ? "Lance un morceau" : "Vérifie l’accès Automatisation"
      }
    }
  }
}
