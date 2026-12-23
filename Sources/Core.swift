import CoreGraphics
import Foundation

struct ClockState: Codable {
  var end: Date?
  var remaining = 1500
  mutating func start(_ seconds: Int, now: Date = Date()) {
    remaining = max(seconds, 1)
    end = now.addingTimeInterval(Double(remaining))
  }
  mutating func tick(_ now: Date) -> Bool {
    guard let end else { return false }
    remaining = max(0, Int(ceil(end.timeIntervalSince(now))))
    if remaining == 0 {
      self.end = nil
      return true
    }
    return false
  }
  var label: String { String(format: "%02d:%02d", remaining / 60, remaining % 60) }
}
func cleanTitle(_ raw: String) -> String {
  var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
  for suffix in [" - Deezer", " | Deezer", " – Deezer", " • Deezer"] where s.hasSuffix(suffix) {
    s.removeLast(suffix.count)
  }
  return s == "Deezer" ? "" : s
}
func meeting(_ text: String) -> URL? {
  let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
  return links?.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url)
    .first { u in
      guard u.scheme == "https", let h = u.host?.lowercased() else { return false }
      return [
        "meet.google.com", "zoom.us", "teams.microsoft.com", "teams.live.com", "webex.com",
        "facetime.apple.com",
      ].contains { h == $0 || h.hasSuffix("." + $0) }
    }
}

struct FocusCycle: Codable {
  var active = false
  var phase = 0
  var plan: FocusPlan?
  var settings: FocusPlan { plan ?? FocusPlan() }
  var name: String {
    phase % 2 == 0
      ? "Focus · \(phase/2+1)/\(settings.count)"
      : phase == settings.count * 2 - 1 ? "Pause longue" : "Pause courte"
  }
  var duration: Int {
    (phase % 2 == 0
      ? settings.work : phase == settings.count * 2 - 1 ? settings.long : settings.short) * 60
  }
  mutating func next(after deadline: Date, now: Date, clock: inout ClockState) {
    var base = deadline
    while active && base <= now {
      phase += 1
      if phase >= settings.count * 2 {
        active = false
        phase = 0
        clock = ClockState()
        return
      }
      clock.start(duration, now: base)
      base = clock.end!
      _ = clock.tick(now)
    }
  }
}
struct SessionState: Codable {
  var clock = ClockState()
  var cycle = FocusCycle()
}
func tabOrder(_ saved: String, count: Int) -> [Int] {
  var seen = Set<Int>()
  return (saved.split(separator: ",").compactMap { Int($0) } + Array(0..<count)).filter {
    (0..<count).contains($0) && seen.insert($0).inserted
  }
}
func remainingTime(_ t: Double) -> String {
  guard t.isFinite, t >= 0, t < 864000 else { return "--:--" }
  return String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
}
func agentDecision(_ decision: Bool?) -> String {
  guard let decision else { return "{}" }
  return
    #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"\#(decision ? "allow":"deny")"}}}"#
}
func downloadPartial(_ name: String) -> Bool {
  ["crdownload", "download", "part", "partial"].contains(
    (name as NSString).pathExtension.lowercased())
}

struct FocusPlan: Codable {
  var work = 25, short = 5, long = 15, count = 4
  init(_ defaults: UserDefaults? = nil) {
    guard let defaults else { return }
    func read(_ key: String, _ fallback: Int, _ maxValue: Int) -> Int {
      let n = defaults.integer(forKey: key)
      return (1...maxValue).contains(n) ? n : fallback
    }
    work = read("workMinutes", 25, 180)
    short = read("shortMinutes", 5, 60)
    long = read("longMinutes", 15, 120)
    count = read("rounds", 4, 12)
  }
}
struct Stopwatch: Codable {
  var started: Date?
  var accumulated: TimeInterval = 0
  var laps = [TimeInterval]()
  func elapsed(at now: Date) -> TimeInterval {
    accumulated + (started.map { max(0, now.timeIntervalSince($0)) } ?? 0)
  }
  mutating func toggle(_ now: Date = Date()) {
    if started == nil {
      started = now
    } else {
      accumulated = elapsed(at: now)
      started = nil
    }
  }
  mutating func lap(_ now: Date = Date()) {
    guard started != nil else { return }
    laps.append(elapsed(at: now))
  }
  static func label(_ value: TimeInterval) -> String {
    let v = Int(max(0, min(value, 3_153_600_000)) * 10)
    return String(format: "%02d:%02d:%02d.%d", v / 36000, v / 600 % 60, v / 10 % 60, v % 10)
  }
}
struct Alarm: Codable, Identifiable {
  var id = UUID()
  let name: String
  let end: Date
  func remaining(_ now: Date) -> Int { max(0, Int(ceil(end.timeIntervalSince(now)))) }
}
struct Notice: Equatable {
  let text: String
  let priority: Int
  let page: Int
}
struct NoticeQueue {
  private(set) var items = [Notice]()
  mutating func insert(_ n: Notice) {
    guard !items.contains(n), !n.text.isEmpty else { return }
    let i = items.firstIndex { $0.priority < n.priority } ?? items.count
    items.insert(n, at: i)
    if items.count > 25 { items.removeLast() }
  }
  mutating func pop() -> Notice? { items.isEmpty ? nil : items.removeFirst() }
}
struct BatteryReading: Equatable {
  let percent: Int
  let charging: Bool
  let plugged: Bool
  var label: String { (charging ? "ϟ " : "") + "\(percent)%" }
  init?(_ data: [String: Any]) {
    guard data["Type"] as? String == "InternalBattery",
      let current = data["Current Capacity"] as? Int, let capacity = data["Max Capacity"] as? Int,
      capacity > 0, (0...capacity).contains(current)
    else { return nil }
    percent = Int((Double(current) * 100 / Double(capacity)).rounded())
    charging = data["Is Charging"] as? Bool == true
    plugged = charging || data["Power Source State"] as? String == "AC Power"
  }
  func change(from old: Self?) -> String? {
    guard let old else { return nil }
    if plugged != old.plugged { return plugged ? "Secteur" : "Batterie" }
    if percent == 100 && old.percent < 100 { return "Chargé" }
    if !plugged && old.percent > 20 && percent <= 20 { return "Batterie faible" }
    return nil
  }
}
struct EarbudCharge: Equatable {
  let left: Int?, right: Int?, box: Int?
  init?(_ fields: [String: Any]) {
    func value(_ key: String) -> Int? {
      guard let string = fields["device_batteryLevel" + key] as? String else { return nil }
      let trim = string.trimmingCharacters(in: .whitespaces)
      guard trim.hasSuffix("%"), let v = Int(trim.dropLast().trimmingCharacters(in: .whitespaces)),
        (0...100).contains(v)
      else { return nil }
      return v
    }
    left = value("Left")
    right = value("Right")
    box = value("Case")
    if left == nil && right == nil && box == nil { return nil }
  }
  var label: String {
    [("G", left), ("D", right), ("Boîtier", box)].compactMap { k, v in v.map { "\(k) \($0) %" } }
      .joined(separator: "   ")
  }
  static func parse(_ data: Data) -> [String: Self] {
    guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let entries = root["SPBluetoothDataType"] as? [[String: Any]]
    else { return [:] }
    var result = [String: Self]()
    for entry in entries {
      for device in entry["device_connected"] as? [[String: [String: Any]]] ?? [] {
        for (name, fields) in device { result[name] = Self(fields) }
      }
    }
    return result
  }
}
struct NotchGeometry {
  let screen: CGRect, gap: CGFloat, top: CGFloat, width: CGFloat, depth: CGFloat
  init(screen: CGRect, gap: CGFloat?, safe: CGFloat, width: CGFloat, depth: CGFloat) {
    self.screen = screen
    self.gap = gap.map { max(120, $0) } ?? 94
    top = max(safe, 28)
    self.width = min(screen.width, max(640, min(980, width)))
    self.depth = min(screen.height - top, max(288, min(600, depth)))
  }
  func frame(_ open: Bool, peeking: Bool = false) -> CGRect {
    let w = open ? width : min(screen.width, gap + (peeking ? 196 : 158))
    let h = top + (open ? depth : peeking ? 10 : 4)
    return CGRect(x: screen.midX - w / 2, y: screen.maxY - h, width: w, height: h)
  }
}
func agendaInterval(_ selected: Date, week: Bool, calendar: Calendar = .current) -> DateInterval {
  let first = calendar.startOfDay(for: selected)
  return DateInterval(
    start: first, end: calendar.date(byAdding: .day, value: week ? 7 : 1, to: first)!)
}
func overlaps(_ start: Date, _ end: Date, _ interval: DateInterval) -> Bool {
  start < interval.end && (end > interval.start || start == end && start >= interval.start)
}
func allowedClipboard(_ types: [String]) -> Bool {
  let blocked = [
    "concealed", "transient", "1password", "autogenerated", "password",
    "org.nspasteboard.sensitive",
  ]
  return !types.contains { type in blocked.contains { type.lowercased().contains($0) } }
}
func agentActivity(_ data: Data, agent: String) -> (id: String, text: String)? {
  guard ["Codex", "Claude"].contains(agent), data.count <= 65536,
    let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let event = object["hook_event_name"] as? String,
    let session = object["session_id"] as? String, !session.isEmpty,
    let status = [
      "SessionStart": "Ouvert", "UserPromptSubmit": "En cours", "PreToolUse": "Outil en cours",
      "Stop": "Terminé", "SessionEnd": "Fermé",
    ][event]
  else { return nil }
  let id = String(session.filter { $0.isHexDigit || $0.isNumber }.suffix(8))
  guard !id.isEmpty else { return nil }
  return (agent + " · " + id, status)
}

struct ScriptCursor {
  let words: [String]
  private(set) var progress: Int
  var fraction: Double { words.isEmpty ? 0 : Double(progress) / Double(words.count) }
  private static func tokenize(_ text: String) -> [String] {
    text.folding(
      options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR")
    )
    .split { !$0.isLetter && !$0.isNumber }.map(String.init)
  }
  init(_ script: String, from fraction: Double = 0) {
    words = Self.tokenize(script)
    progress = Int(Double(words.count) * max(0, min(1, fraction)))
  }
  // Partial speech results replace previous hypotheses, so match their suffix in a local window.
  mutating func follow(_ text: String) {
    let said = Self.tokenize(String(text.suffix(180)))
    guard !words.isEmpty, progress < words.count, !said.isEmpty else { return }
    for count in stride(from: min(5, said.count), through: 1, by: -1) {
      let suffix = said.suffix(count)
      if count == 1 && (said.count > 1 || words[progress] != said.last) { continue }
      for end in (progress + 1)...min(words.count, progress + 14) where end >= count {
        if words[(end - count)..<end].elementsEqual(suffix) {
          progress = end
          return
        }
      }
    }
  }
}

struct MonthGrid {
  let start: Date
  let days: [Date]
  let interval: DateInterval
  let calendar: Calendar
  init(_ date: Date, calendar: Calendar = .current) {
    self.calendar = calendar
    let month = calendar.dateInterval(of: .month, for: date)!
    start = month.start
    let offset = (calendar.component(.weekday, from: month.start) + 5) % 7
    let first = calendar.date(byAdding: .day, value: -offset, to: month.start)!
    days = (0..<42).map { calendar.date(byAdding: .day, value: $0, to: first)! }
    interval = DateInterval(start: first, end: calendar.date(byAdding: .day, value: 42, to: first)!)
  }
  func markedDays(_ events: [(Date, Date)]) -> Set<Date> {
    var marks = Set<Date>()
    for (begin, end) in events where overlaps(begin, end, interval) {
      var day = calendar.startOfDay(for: max(begin, interval.start))
      repeat {
        marks.insert(day)
        guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
        day = next
      } while day < min(end, interval.end)
    }
    return marks
  }
}

struct DatedTask: Codable, Identifiable, Equatable {
  var id = UUID()
  var name: String
  var day: DateComponents
  var done = false
  init?(_ raw: String, on date: Date, calendar: Calendar = .current) {
    let title = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else { return nil }
    name = title
    day = calendar.dateComponents([.era, .year, .month, .day], from: date)
  }
  func matches(_ date: Date, calendar: Calendar = .current) -> Bool {
    day == calendar.dateComponents([.era, .year, .month, .day], from: date)
  }
}

enum TransportButton: Hashable {
  case play, pause, previous, next, shuffle, repeatMode
  init?(_ label: String) {
    switch label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
    case "play", "lecture", "lire", "reprendre la lecture", "player_control_play": self = .play
    case "pause", "mettre en pause", "player_control_pause": self = .pause
    case "previous", "previous track", "précédent", "titre précédent", "player_control_prev",
      "player_control_previous":
      self = .previous
    case "next", "next track", "suivant", "titre suivant", "player_control_next": self = .next
    case "aléatoire", "lecture aléatoire", "shuffle", "player_control_shuffle": self = .shuffle
    case "repeat", "répétition", "répéter", "player_control_repeat": self = .repeatMode
    default: return nil
    }
  }
}

struct DesktopMetadata {
  var title = "", artist = "", album = ""
  var id: String?
  var elapsed: Double?, duration: Double?
  static func seconds(_ text: String) -> Double? {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard (2...3).contains(parts.count), parts[0].count <= 3,
      parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy({ (48...57).contains($0) }) }),
      parts.dropFirst().allSatisfy({ $0.count == 2 && (Int($0) ?? 60) < 60 })
    else { return nil }
    return parts.reduce(0.0) { $0 * 60 + (Double($1) ?? 0) }
  }
  mutating func add(_ name: String, tag: String, link: URL?) {
    let value = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(512))
    guard !value.isEmpty else { return }
    switch tag {
    case "player_track_title", "track-title": title = value
    case "player_track_artist", "track-artist": artist = value
    case "player_track_album", "track-album": album = value
    case "player_elapsed", "slider-counter-current": elapsed = Self.seconds(value)
    case "player_duration", "slider-counter-max": duration = Self.seconds(value)
    default: break
    }
    guard let link, link.scheme == "https", ["www.deezer.com", "deezer.com"].contains(link.host),
      link.user == nil, link.password == nil, link.port == nil,
      let key = link.pathComponents.last, key.count <= 20, !key.isEmpty,
      key.utf8.allSatisfy({ (48...57).contains($0) })
    else { return }
    switch link.pathComponents.dropLast().last {
    case "track":
      title = value
      id = key
    case "artist": if artist.isEmpty { artist = value }
    case "album": if album.isEmpty { album = value }
    default: break
    }
  }
}

struct WidgetLayout {
  var columns: [Int]
  var sizes: [Double]
  init(_ values: [Int], _ saved: String) {
    columns = values
    let parts = saved.split(separator: ",", omittingEmptySubsequences: false)
    sizes = values.indices.map { index in
      guard parts.indices.contains(index), let number = Double(parts[index]), number.isFinite else {
        return 1
      }
      return min(1.45, max(0.65, number))
    }
  }
  var serialized: String { sizes.map { String($0) }.joined(separator: ",") }
  var visible: [Int] { columns.indices.filter { columns[$0] > 0 } }
  mutating func move(from: Int, to: Int) {
    guard columns.indices.contains(from), columns.indices.contains(to), from != to else { return }
    columns.insert(columns.remove(at: from), at: to)
    sizes.insert(sizes.remove(at: from), at: to)
  }
  func widths(_ width: CGFloat, split: Double) -> [CGFloat] {
    let ids = visible
    guard !ids.isEmpty else { return [] }
    let space = max(0, width - CGFloat(ids.count - 1))
    if ids.count == 2 {
      let left = min(0.62, max(0.38, split))
      return [space * left, space * (1 - left)]
    }
    let weights = ids.map { index -> Double in
      let base: Double
      switch columns[index] {
      case 1: base = 1.22
      case 7: base = 0.88
      case 6: base = 1.16
      default: base = 1
      }
      return sizes[index] * base
    }
    let total = weights.reduce(0, +)
    let minimum = min(178, space / CGFloat(ids.count))
    let remaining = space - minimum * CGFloat(ids.count)
    return weights.map { minimum + remaining * $0 / total }
  }
}

func seekPosition(_ x: Double, _ width: Double, _ duration: Double) -> Double {
  guard x.isFinite, width.isFinite, width > 0, duration.isFinite, duration > 0 else { return 0 }
  return min(1, max(0, x / width)) * duration
}

struct Lyrics: Codable, Equatable {
  struct Line: Codable, Equatable {
    let time: Double
    let text: String
  }
  let lines: [Line]
  init?(_ raw: String) {
    var offset = 0.0
    var items = [Line]()
    for row in raw.split(whereSeparator: \.isNewline) {
      var rest = row[...]
      var times = [Double]()
      while rest.first == "[", let end = rest.firstIndex(of: "]") {
        let tag = rest[rest.index(after: rest.startIndex)..<end]
        rest = rest[rest.index(after: end)...]
        if tag.hasPrefix("offset:"), let ms = Int(tag.dropFirst(7)), (-60000...60000).contains(ms) {
          offset = Double(ms) / 1000
          continue
        }
        let parts = tag.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let minute = Int(parts[0]), (0...999).contains(minute),
          parts[1].allSatisfy({ $0.isNumber || $0 == "." }), let seconds = Double(parts[1]),
          (0..<60).contains(seconds)
        else { continue }
        times.append(Double(minute * 60) + seconds)
      }
      let text = rest.trimmingCharacters(in: .whitespaces)
      for time in times { items.append(Line(time: time, text: text)) }
    }
    guard items.contains(where: { !$0.text.isEmpty }) else { return nil }
    lines = items.sorted { $0.time < $1.time }.map {
      Line(time: max(0, $0.time - offset), text: $0.text)
    }
  }
  func current(_ time: Double) -> Int {
    var low = 0
    var high = lines.count
    while low < high {
      let mid = (low + high) / 2
      if lines[mid].time <= time { low = mid + 1 } else { high = mid }
    }
    return low - 1
  }
}

struct Notebook: Codable {
  struct Note: Identifiable, Codable {
    let id: UUID
    var title: String
    var text: String
  }
  var notes: [Note]
  var selected: UUID
  init(_ legacy: String) {
    let first = Note(id: UUID(), title: "Note rapide", text: legacy)
    notes = [first]
    selected = first.id
  }
  var index: Int { notes.firstIndex { $0.id == selected } ?? 0 }
  mutating func add() {
    let item = Note(id: UUID(), title: "Note \(notes.count+1)", text: "")
    notes.insert(item, at: 0)
    selected = item.id
  }
  mutating func remove() {
    guard notes.count > 1 else { return }
    notes.remove(at: index)
    selected = notes[0].id
  }
}
