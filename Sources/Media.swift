import AppKit

enum Player: String, CaseIterable {
  case integrated = "Deezer · intégré"
  case chrome = "Deezer · Chrome"
  case safari = "Deezer · Safari"
  case music = "Musique"
  case spotify = "Spotify"
  var app: String {
    switch self {
    case .integrated: return "Deezer"
    case .chrome: return "Google Chrome"
    case .safari: return "Safari"
    case .music: return "Music"
    case .spotify: return "Spotify"
    }
  }
  var id: String {
    switch self {
    case .integrated: return "com.imiximik.titt"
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
        return (name of current track) & "  ·  " & (artist of current track) & linefeed & (player position as integer) & linefeed & (duration of current track as integer) & linefeed & (sound volume as integer)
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
  let deezer = DeezerWindow()
  @Published var elapsed = 0.0
  @Published var duration = 0.0
  @Published var volume = -1.0
  @Published var art: URL?
  @Published var lyric = ""
  @Published var next = ""
  func clear() {
    track = ""
    art = nil
    lyric = ""
    next = ""
    duration = 0
    elapsed = 0
    volume = -1
  }
  func launch() {
    if source == .integrated {
      enabled = true
      deezer.open()
    } else {
      source.launch()
    }
  }
  func control(_ key: Int) {
    if source == .integrated {
      if !enabled { enabled = true }
      deezer.command(key == 16 ? "toggle" : key == 18 ? "back" : "next")
      return
    }
    if source.web || !enabled {
      mediaKey(key)
      return
    }
    run(key == 16 ? "playpause" : key == 18 ? "previous track" : "next track")
  }
  func run(_ cmd: String) {
    let p = source
    guard !p.web, p != .integrated else { return }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    proc.arguments = ["-e", "tell application \"\(p.app)\" to \(cmd)"]
    proc.standardOutput = FileHandle.nullDevice
    do { try proc.run() } catch { hint = error.localizedDescription }
  }
  func setVolume(_ value: Double) {
    volume = max(0, min(1, value))
    if source == .integrated {
      deezer.command("volume:\(volume)")
    } else {
      run("set sound volume to \(Int(volume*100))")
    }
  }
  func seek(_ value: Double) {
    elapsed = max(0, min(duration, value))
    if source == .integrated {
      deezer.command("seek:\(elapsed)")
    } else {
      run("set player position to \(Int(elapsed))")
    }
  }
  @Published var track = ""
  @Published var hint = "Active le suivi du titre"
  @Published var source =
    Player(rawValue: UserDefaults.standard.string(forKey: "source") ?? "") ?? .chrome
  {
    didSet {
      if oldValue == .integrated && source != oldValue { deezer.stop() }
      UserDefaults.standard.set(source.rawValue, forKey: "source")
      clear()
      refresh()
    }
  }
  @Published var enabled = UserDefaults.standard.bool(forKey: "follow") {
    didSet {
      UserDefaults.standard.set(enabled, forKey: "follow")
      clear()
      refresh()
    }
  }
  var adjusting = false
  private var busy = false
  func refresh() {
    guard !adjusting else { return }
    guard enabled else {
      hint = "Active le suivi du titre"
      return
    }
    if source == .integrated {
      deezer.inspect(self)
      return
    }
    guard !busy else { return }
    let p = source
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: p.id).isEmpty else {
      clear()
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
        guard !self.adjusting, self.enabled, self.source == p else { return }
        let parts = title.components(separatedBy: "\n")
        if !p.web && parts.count >= 4 {
          self.track = parts[0]
          self.elapsed = Double(parts[1]) ?? 0
          self.duration = (Double(parts[2]) ?? 0) / (p == .spotify ? 1000 : 1)
          self.volume = (Double(parts[3]) ?? 0) / 100
        } else {
          self.clear()
          self.track = title
        }
        self.hint = ok ? "Lance un morceau" : "Vérifie l’accès Automatisation"
      }
    }
  }
}
