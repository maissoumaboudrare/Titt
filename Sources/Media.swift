import AppKit

enum Player: String, CaseIterable {
  case integrated = "Deezer · intégré"
  case chrome = "Deezer · Chrome"
  case safari = "Deezer · Safari"
  case desktop = "Deezer · application"
  case music = "Musique"
  case spotify = "Spotify"
  case system = "Lecteur actif de macOS"

  var id: String? {
    switch self {
    case .integrated, .system: return nil
    case .chrome: return "com.google.Chrome"
    case .safari: return "com.apple.Safari"
    case .desktop: return "com.deezer.deezer-desktop"
    case .music: return "com.apple.Music"
    case .spotify: return "com.spotify.client"
    }
  }

  var web: Bool { self == .chrome || self == .safari }
  var usesSystemKeys: Bool { self == .desktop || self == .system }

  func launch() {
    guard let id, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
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

  var browserScript: String {
    let execute =
      self == .chrome
      ? "execute candidate javascript pageCode"
      : "do JavaScript pageCode in candidate"
    let probe = execute.replacingOccurrences(of: "candidate", with: "probeTab")
      .replacingOccurrences(of: "pageCode", with: "probeCode")
    let titleProperty = self == .chrome ? "title" : "name"
    return """
      on run argv
        set pageCode to item 1 of argv
        set queryOnly to (item 2 of argv is "read")
        set probeCode to ""
        if (count argv) > 2 then set probeCode to item 3 of argv
        tell application id "\(id!)"
          with timeout of 5 seconds
            set matchesList to {}
            repeat with browserWindow in windows
              repeat with tabIndex from 1 to count tabs of browserWindow
                set browserTab to tab tabIndex of browserWindow
                set addressText to URL of browserTab
                considering case
                  if addressText is not missing value and (addressText starts with "https://www.deezer.com/" or addressText starts with "https://deezer.com/") then
                    set end of matchesList to browserTab
                  end if
                end considering
              end repeat
            end repeat
            if (count matchesList) is 0 then return "TITT:no-tab"
            set candidate to item 1 of matchesList
            if (count matchesList) > 1 then
              if probeCode is "" then return "TITT:multiple"
              set candidate to missing value
              set pausedCount to 0
              set pausedTab to missing value
              repeat with tabRef in matchesList
                set probeTab to contents of tabRef
                try
                  set probeResult to \(probe)
                  if probeResult is "active" then
                    if candidate is not missing value then return "TITT:multiple"
                    set candidate to probeTab
                  else if probeResult is "pausedMatch" then
                    set pausedCount to pausedCount + 1
                    set pausedTab to probeTab
                  else if probeResult is not "inactive" then
                    return "TITT:multiple"
                  end if
                on error
                  return "TITT:multiple"
                end try
              end repeat
              if candidate is missing value and pausedCount is 1 then set candidate to pausedTab
              if candidate is missing value then return "TITT:multiple"
            end if
            if pageCode is not "" then
              try
                set pageResult to \(execute)
                if pageResult is not missing value and pageResult is not "" then return pageResult
                return "TITT:no-tab"
              on error
                if not queryOnly then return "TITT:blocked"
                return "TITT:blocked" & linefeed & (get \(titleProperty) of candidate)
              end try
            end if
            return "TITT:title" & linefeed & (get \(titleProperty) of candidate)
          end timeout
        end tell
      end run
      """
  }

  var nativeSnapshotScript: String {
    let modes =
      self == .music
      ? "(shuffle enabled as text) & ASCII character 31 & ((song repeat is not off) as text)"
      : "(shuffling as text) & ASCII character 31 & (repeating as text)"
    return """
      tell application id "\(id!)"
        with timeout of 5 seconds
          if player state is stopped then return ""
          set currentSong to current track
          set isPlaying to (player state is playing)
          set modeInfo to ""
          try
            set modeInfo to ASCII character 31 & \(modes)
          end try
          return (name of currentSong) & ASCII character 31 & (artist of currentSong) & ASCII character 31 & (album of currentSong) & ASCII character 31 & (player position as integer) & ASCII character 31 & (duration of currentSong as integer) & ASCII character 31 & (sound volume as integer) & ASCII character 31 & (isPlaying as text) & modeInfo
        end timeout
      end tell
      """
  }
}

private func mediaKey(_ key: Int) {
  for phase in [0xa, 0xb] {
    NSEvent.otherEvent(
      with: .systemDefined, location: .zero,
      modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(phase << 8)),
      timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil, subtype: 8,
      data1: (key << 16) | (phase << 8), data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
  }
}

struct QueueEntry: Decodable, Equatable {
  let name: String
  let artist: String
  let token: String?
}
struct Playback: Decodable, Equatable {
  var title = ""
  var artist = ""
  var album = ""
  var tabTitle = ""
  var key: String?
  var playing: Bool?
  var elapsed: Double?
  var duration: Double?
  var volume: Double?
  var seekable = false
  var previous = false
  var next = false
  var toggle = false
  var artwork = ""
  var lyric = ""
  var upcoming = ""
  var lyrics = false
  var queue = false
  var favorite: Bool?
  var shuffle = false
  var shuffled: Bool?
  var repeatAvailable = false
  var repeating: Bool?
  var previousLine = ""
  var nextLine = ""
  var entries = [QueueEntry]()
  var playablePlaylist: String?

  var artworkURL: URL? {
    guard let url = URL(string: artwork), url.scheme == "https",
      let host = url.host?.lowercased(), url.user == nil, url.password == nil, url.port == nil,
      host == "dzcdn.net" || host.hasSuffix(".dzcdn.net") || host.hasSuffix(".deezer.com")
    else { return nil }
    return url
  }

  mutating func sanitize() {
    if let duration, !duration.isFinite || duration <= 0 || duration >= 864_000 {
      self.duration = nil
    }
    if let elapsed, let duration, elapsed.isFinite {
      self.elapsed = max(0, min(duration, elapsed))
    } else {
      self.elapsed = nil
    }
    if let volume, !volume.isFinite || !(0...1).contains(volume) { self.volume = nil }
    seekable = seekable && elapsed != nil
  }
}

enum PlaybackAction {
  case toggle, previous, next, lyrics, queue, favorite
  case shuffle, repeatMode
  case entry(String)
  case start(String)
  case seek(Double)
  case volume(Double)

  var webCommand: String {
    switch self {
    case .toggle: return "toggle"
    case .previous: return "previous"
    case .next: return "next"
    case .lyrics: return "lyrics"
    case .queue: return "queue"
    case .favorite: return "favorite"
    case .shuffle: return "shuffle"
    case .repeatMode: return "repeat"
    case .entry(let token): return "entry:" + token
    case .start(let id): return "start:" + id
    case .seek(let value): return "seek:\(value)"
    case .volume(let value): return "volume:\(value)"
    }
  }

  func nativeCommand(for player: Player) -> String? {
    switch self {
    case .shuffle:
      return player == .music
        ? "set shuffle enabled to not (shuffle enabled)" : "set shuffling to not (shuffling)"
    case .repeatMode:
      if player == .spotify { return "set repeating to not (repeating)" }
      return """
        if song repeat is off then
          set song repeat to all
        else if song repeat is all then
          set song repeat to one
        else
          set song repeat to off
        end if
        """
    case .toggle: return "playpause"
    case .previous: return "previous track"
    case .next: return "next track"
    case .seek(let value): return "set player position to \(Int(value))"
    case .volume(let value): return "set sound volume to \(Int((value * 100).rounded()))"
    default: return nil
    }
  }

  var systemKey: Int? {
    switch self {
    case .toggle: return 16
    case .previous: return 18
    case .next: return 17
    default: return nil
    }
  }
}

func runAppleScript(
  _ script: String, _ arguments: [String] = [], completion: @escaping (String?) -> Void
) {
  DispatchQueue.global(qos: .utility).async {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    process.arguments = ["-e", script] + arguments
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    let response: String?
    do {
      try process.run()
      let timeout = DispatchWorkItem {
        if process.isRunning { process.terminate() }
      }
      DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 8, execute: timeout)
      let output = pipe.fileHandleForReading.readDataToEndOfFile()
      process.waitUntilExit()
      timeout.cancel()
      response =
        process.terminationStatus == 0 && output.count <= 2 * 1024 * 1024
        ? String(decoding: output, as: UTF8.self).trimmingCharacters(in: .newlines) : nil
    } catch { response = nil }
    DispatchQueue.main.async { completion(response) }
  }
}

final class Media: ObservableObject {
  @Published var localLyrics = restored("lyricsBySong", [String: Lyrics]()) {
    didSet { saveLocal(localLyrics, "lyricsBySong") }
  }
  var lyricKey: String {
    guard !playback.title.isEmpty else { return "" }
    return [playback.title, playback.artist, playback.album].joined(separator: "\u{1f}")
  }
  let deezer = DeezerWindow()
  @Published private(set) var playback = Playback()
  @Published private(set) var hint = "Active le suivi du lecteur."
  @Published private(set) var commandFeedback = ""
  @Published private(set) var isCommandPending = false

  @Published var source =
    Player(rawValue: UserDefaults.standard.string(forKey: "source") ?? "") ?? .chrome
  {
    didSet {
      guard source != oldValue else { return }
      if oldValue == .integrated { deezer.stop() }
      UserDefaults.standard.set(source.rawValue, forKey: "source")
      resetRequest()
    }
  }

  @Published var enabled = UserDefaults.standard.bool(forKey: "follow") {
    didSet {
      guard oldValue != enabled else { return }
      UserDefaults.standard.set(enabled, forKey: "follow")
      resetRequest()
    }
  }

  @Published var desktopControls = UserDefaults.standard.bool(forKey: "desktopControls") {
    didSet {
      guard desktopControls != oldValue else { return }
      UserDefaults.standard.set(desktopControls, forKey: "desktopControls")
      if source == .desktop { resetRequest() }
    }
  }
  var usesGlobalKeys: Bool { source == .system || (source == .desktop && !desktopControls) }
  @Published var browserDetails = UserDefaults.standard.bool(forKey: "deezerBrowserDetails") {
    didSet {
      guard browserDetails != oldValue else { return }
      UserDefaults.standard.set(browserDetails, forKey: "deezerBrowserDetails")
      if source.web { resetRequest() }
    }
  }

  var adjusting = false
  private(set) var sampledAt = Date.distantPast
  func position(at date: Date) -> Double? {
    guard let elapsed = playback.elapsed, let duration = playback.duration else { return nil }
    let delta = playback.playing == true ? max(0, min(7, date.timeIntervalSince(sampledAt))) : 0
    return min(duration, elapsed + delta)
  }
  #if DEBUG
    func simulate(_ snapshot: Playback) { publish(snapshot, "") }
  #endif
  private var busy = false
  private var commandInFlight = false
  private var generation = 0
  private var automationProblem = false
  private var browserScriptBlocked = false
  private var lastRead = Date.distantPast
  private var applications = [NSObjectProtocol]()

  init() {
    guard !testing else { return }
    deezer.signals.changed = { [weak self] in
      guard let self, self.source == .integrated, self.enabled else { return }
      self.lastRead = .distantPast
      self.refresh()
    }
    let center = NSWorkspace.shared.notificationCenter
    applications = [
      NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
    ]
    .map { name in
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
        guard let self,
          let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
          let identifier = app.bundleIdentifier, identifier == self.source.id
        else { return }
        self.resetRequest()
      }
    }
  }

  deinit {
    let center = NSWorkspace.shared.notificationCenter
    applications.forEach { center.removeObserver($0) }
  }

  var track: String {
    if playback.title.isEmpty { return cleanTitle(playback.tabTitle) }
    return [playback.title, playback.artist].filter { !$0.isEmpty }.joined(separator: " · ")
  }

  private func publish(_ value: Playback = Playback(), _ message: String) {
    var checked = value
    checked.sanitize()
    sampledAt = Date()
    if playback != checked { playback = checked }
    if hint != message { hint = message }
  }

  func clear() {
    if playback != Playback() { playback = Playback() }
    if !commandFeedback.isEmpty { commandFeedback = "" }
  }

  private func resetRequest() {
    generation &+= 1
    lastRead = .distantPast
    automationProblem = false
    browserScriptBlocked = false
    adjusting = false
    clear()
    refresh()
  }

  func retry() { resetRequest() }

  func launch() {
    if source == .integrated {
      deezer.open()
      if !enabled { enabled = true }
      retry()
    } else {
      source.launch()
      retry()
    }
  }

  func closeIntegrated() {
    deezer.stop()
    resetRequest()
  }

  private static func desktopTitle(_ pid: pid_t) -> String {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.4)
    var window: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(app, kAXMainWindowAttribute as CFString, &window) == .success,
      let window, CFGetTypeID(window) == AXUIElementGetTypeID()
    else { return "" }
    var value: CFTypeRef?
    let element = window as! AXUIElement
    AXUIElementSetMessagingTimeout(element, 0.4)
    guard AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &value) == .success
    else { return "" }
    return cleanTitle(String((value as? String ?? "").prefix(512)))
  }

  func refresh() {
    guard !adjusting, !busy, !commandInFlight else { return }
    let player = source
    if player.usesSystemKeys {
      if player == .desktop, enabled, AXIsProcessTrusted(), let id = player.id,
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
      {
        guard Date().timeIntervalSince(lastRead) >= 3 else { return }
        busy = true
        lastRead = Date()
        let request = generation
        let pid = app.processIdentifier
        let detailed = desktopControls
        DispatchQueue.global(qos: .utility).async { [weak self] in
          let title = Self.desktopTitle(pid)
          let state = detailed ? DesktopPlayer.read(pid: pid, title: title)?.playback : nil
          DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.busy = false
            guard request == self.generation else {
              self.refresh()
              return
            }
            if detailed {
              self.publish(
                state ?? Playback(tabTitle: title),
                state == nil
                  ? "Commandes Deezer non exposées. Voir les options." : "Commandes de Deezer")
              return
            }
            self.publish(
              Playback(tabTitle: title),
              title.isEmpty
                ? "Titre indisponible · touches macOS" : "Fenêtre Deezer · touches macOS")
          }
        }
      } else {
        if player == .desktop && desktopControls {
          publish(
            !enabled
              ? "Active le suivi du lecteur."
              : !AXIsProcessTrusted()
                ? "Accès Accessibilité requis pour le contrôle ciblé." : "Ouvre Deezer sur le Mac.")
          return
        }
        publish(
          player == .desktop
            ? "Touches macOS · titre via Accessibilité si autorisée." : "Lecteur actif de macOS.")
      }
      return
    }
    guard enabled else {
      publish("Active le suivi du lecteur.")
      return
    }
    guard !automationProblem else { return }
    if player == .integrated && !deezer.isOpen {
      publish("Ouvre Deezer dans Titt.")
      return
    }
    if let id = player.id,
      NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
    {
      publish("Ouvre le lecteur.")
      return
    }
    // Throttle regardless of how often the host requests updates.
    let minimum: TimeInterval = player == .integrated ? 1 : player.web ? 4 : 3
    let now = Date()
    guard now.timeIntervalSince(lastRead) >= minimum else { return }
    lastRead = now
    busy = true
    let request = generation
    let finish: (String?) -> Void = { [weak self] text in
      guard let self else { return }
      self.busy = false
      guard request == self.generation else {
        self.refresh()
        return
      }
      guard !self.adjusting, self.enabled, !self.commandInFlight else { return }
      if player == .integrated || player.web {
        self.applyWebOutput(text, player: player)
      } else {
        self.applyNativeOutput(text, player: player)
      }
    }
    if player == .integrated {
      deezer.evaluate(DeezerPage.script(), completion: finish)
    } else if player.web {
      let script = browserDetails && !browserScriptBlocked ? DeezerPage.script() : ""
      runAppleScript(
        player.browserScript,
        [script, "read", script.isEmpty ? "" : DeezerPage.script("probe", expected: playback.key)],
        completion: finish)
    } else {
      runAppleScript(player.nativeSnapshotScript, completion: finish)
    }
  }

  private func applyWebOutput(_ result: String?, player: Player) {
    guard let result else {
      if player.web { automationProblem = true }
      publish(
        player.web
          ? "Vérifie l’accès Automatisation puis réessaie."
          : "Lecteur indisponible dans cette page.")
      return
    }
    let message = result.components(separatedBy: "\n").first ?? ""
    switch message {
    case "TITT:no-tab":
      publish("Ouvre un onglet Deezer dans le navigateur sélectionné.")
    case "TITT:multiple":
      publish("Plusieurs onglets Deezer. Laisse un seul lecteur actif ou ferme les doublons.")
    case "TITT:blocked", "TITT:title":
      if message == "TITT:blocked" { browserScriptBlocked = true }
      let rawTitle = String(result.dropFirst(message.count + 1).prefix(512))
      let status =
        browserScriptBlocked
        ? "JavaScript inaccessible. Seul le titre de l’onglet est disponible."
        : "Seul le titre de l’onglet est disponible."
      publish(Playback(tabTitle: rawTitle), status)
    default:
      if let state = try? JSONDecoder().decode(Playback.self, from: Data(result.utf8)) {
        publish(state, state.title.isEmpty ? "Lance un morceau dans Deezer." : "")
      } else {
        publish("Données de lecture indisponibles.")
      }
    }
  }

  private func applyNativeOutput(_ result: String?, player: Player) {
    guard let result else {
      automationProblem = true
      publish("Vérifie l’accès Automatisation puis réessaie.")
      return
    }
    let values = result.components(separatedBy: "\u{1f}")
    guard values.count == 7 || values.count == 9 else {
      publish("Lance un morceau.", nativeControls: true)
      return
    }
    let duration = Double(values[4]).map { $0 / (player == .spotify ? 1000 : 1) }
    publish(
      Playback(
        title: String(values[0].prefix(512)), artist: String(values[1].prefix(512)),
        album: String(values[2].prefix(512)), playing: values[6] == "true",
        elapsed: Double(values[3]), duration: duration, volume: Double(values[5]).map { $0 / 100 },
        seekable: true, previous: true, next: true, toggle: true,
        shuffle: values.count == 9, shuffled: values.count == 9 ? values[7] == "true" : nil,
        repeatAvailable: values.count == 9, repeating: values.count == 9 ? values[8] == "true" : nil
      ), "")
  }

  private func publish(_ message: String, nativeControls: Bool = false) {
    publish(
      Playback(previous: nativeControls, next: nativeControls, toggle: nativeControls), message)
  }

  func can(_ action: PlaybackAction) -> Bool {
    if isCommandPending { return false }
    if usesGlobalKeys { return action.systemKey != nil }
    guard enabled || (testing && !track.isEmpty) else { return false }
    switch action {
    case .toggle: return playback.toggle
    case .previous: return playback.previous
    case .next: return playback.next
    case .lyrics: return playback.lyrics
    case .queue: return playback.queue
    case .favorite: return playback.favorite != nil
    case .shuffle: return playback.shuffle
    case .repeatMode: return playback.repeatAvailable
    case .entry(let token):
      return playback.key != nil && playback.entries.contains { $0.token == token }
    case .start(let id): return playback.playablePlaylist == id
    case .seek(let value):
      return playback.seekable && value.isFinite && value >= 0 && value <= (playback.duration ?? 0)
    case .volume(let value):
      return playback.volume != nil && value.isFinite && (0...1).contains(value)
    }
  }

  func perform(_ action: PlaybackAction) {
    guard can(action), !commandInFlight else { return }
    let player = source
    if usesGlobalKeys {
      if let key = action.systemKey { mediaKey(key) }
      return
    }
    commandInFlight = true
    isCommandPending = true
    commandFeedback = ""
    // Discard any read that overlapped the command.
    generation &+= 1
    let request = generation
    let finish: (String?) -> Void = { [weak self] value in
      guard let self else { return }
      self.commandInFlight = false
      self.isCommandPending = false
      if request == self.generation {
        switch value {
        case "ok": break
        case "changed": self.commandFeedback = "Le morceau a changé. Réessaie."
        case "TITT:multiple": self.commandFeedback = "Garde un seul onglet Deezer."
        default: self.commandFeedback = "Commande indisponible dans ce lecteur."
        }
        self.lastRead = .distantPast
      }
      self.refresh()
    }
    if player == .desktop, desktopControls, let id = player.id,
      let process = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    {
      let pid = process.processIdentifier
      let expected = playback
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let current = DesktopPlayer.read(pid: pid, title: "")
        DispatchQueue.main.async { [weak self] in
          guard let self, self.generation == request, self.source == player, self.enabled,
            self.desktopControls, let current
          else {
            finish(nil)
            return
          }
          DispatchQueue.global(qos: .userInitiated).async {
            let code = current.press(action, expected: expected)
            DispatchQueue.main.async { finish(code) }
          }
        }
      }
    } else if player == .integrated || player.web {
      let script = DeezerPage.script(action.webCommand, expected: playback.key)
      if player == .integrated {
        deezer.evaluate(script, completion: finish)
      } else {
        runAppleScript(
          player.browserScript,
          [script, "control", DeezerPage.script("probe", expected: playback.key)],
          completion: finish)
      }
    } else if let id = player.id, let command = action.nativeCommand(for: player),
      !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
    {
      runAppleScript(
        """
        tell application id "\(id)"
          with timeout of 5 seconds
            \(command)
          end timeout
        end tell
        return "ok"
        """, completion: finish)
    } else {
      finish(nil)
    }
  }

  func control(_ key: Int) {
    perform(key == 16 ? .toggle : key == 18 ? .previous : .next)
  }
}

extension Media {
  func library(_ receive: @escaping (String) -> Void) {
    let player = source
    guard enabled, player == .integrated || (player.web && browserDetails) else {
      receive("Utilise le suivi avancé ou le lecteur intégré.")
      return
    }
    let done: (String?) -> Void = { [weak self] value in
      guard let self, self.source == player, self.enabled else { return }
      receive(
        value == "ok"
          ? "Bibliothèque ouverte. Charge tes listes, puis clique sur Importer."
          : "Ouvre tes playlists dans Deezer puis clique sur Importer.")
      if value == "ok" { self.revealPlayer() }
    }
    let script = DeezerPage.script("library")
    if player.web {
      runAppleScript(
        player.browserScript,
        [script, "control", DeezerPage.script("probe", expected: playback.key)], completion: done)
    } else {
      deezer.evaluate(script, completion: done)
    }
  }
  func revealPlayer() {
    if source == .integrated {
      deezer.open()
    } else if let id = source.id,
      let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    {
      app.activate()
    } else {
      launch()
    }
  }
  func importPlaylists(_ receive: @escaping ([PlaylistEntry], String) -> Void) {
    let player = source
    guard enabled, player == .integrated || (player.web && browserDetails) else {
      receive([], "Active le suivi et l’accès avancé, ou utilise le lecteur intégré.")
      return
    }
    let finish: (String?) -> Void = { [weak self] value in
      guard let self, self.source == player, self.enabled, !player.web || self.browserDetails else {
        return
      }
      guard value != "TITT:multiple" else {
        receive([], "Garde un seul lecteur Deezer actif pour importer.")
        return
      }
      let items =
        value.flatMap { try? JSONDecoder().decode([PlaylistEntry].self, from: Data($0.utf8)) }?
        .filter { $0.url != nil && !$0.name.isEmpty } ?? []
      receive(
        items,
        items.isEmpty
          ? "Aucune playlist visible. Vérifie la page et les autorisations."
          : "\(items.count) lien(s) détecté(s) sur la page.")
    }
    if player.web {
      runAppleScript(
        player.browserScript,
        [
          DeezerPage.script("playlists"), "control",
          DeezerPage.script("probe", expected: playback.key),
        ], completion: finish)
    } else {
      deezer.evaluate(DeezerPage.script("playlists"), completion: finish)
    }
  }
  func openPlaylist(_ item: PlaylistEntry) {
    guard let url = item.url else { return }
    if source == .integrated {
      deezer.openPlaylist(url)
    } else if source.web, let id = source.id,
      let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    {
      // Reuse the current Deezer tab when possible to avoid ambiguous controls.
      if browserDetails && enabled {
        runAppleScript(
          source.browserScript,
          [
            DeezerPage.script("playlist:" + item.id), "control",
            DeezerPage.script("probe", expected: playback.key),
          ]
        ) { [weak self] result in
          if result == "ok" {
            NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.activate()
          } else if result == "TITT:no-tab" {
            NSWorkspace.shared.open(
              [url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
          } else {
            self?.commandFeedback = "Vérifie l’onglet et l’accès avancé."
          }
        }
      } else {
        NSWorkspace.shared.open(
          [url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
      }
    } else {
      NSWorkspace.shared.open(url)
    }
  }
}

struct PlaylistEntry: Codable, Identifiable, Equatable {
  let id: String
  let name: String
  var url: URL? {
    guard !id.isEmpty, id.utf8.count <= 20, id.utf8.allSatisfy({ (48...57).contains($0) }) else {
      return nil
    }
    return URL(string: "https://www.deezer.com/playlist/" + id)
  }
  static func parse(_ raw: String, name: String) -> PlaylistEntry? {
    guard let u = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
      DeezerPage.allowed(u),
      u.path.range(
        of: #"^/(?:[A-Za-z]{2}(?:-[A-Za-z]{2})?/)?playlist/[0-9]{1,20}/?$"#,
        options: .regularExpression) != nil,
      let host = u.host, ["www.deezer.com", "deezer.com"].contains(host),
      u.pathComponents.dropLast().last == "playlist", let id = u.pathComponents.last
    else { return nil }
    let entry = PlaylistEntry(
      id: id, name: name.isEmpty ? "Playlist " + id : String(name.prefix(120)))
    return entry.url == nil ? nil : entry
  }
}
