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
  var name: String {
    phase % 2 == 0 ? "Focus · \(phase/2+1)/4" : phase == 7 ? "Pause longue" : "Pause courte"
  }
  var duration: Int { phase % 2 == 0 ? 1500 : phase == 7 ? 900 : 300 }
  mutating func next(after deadline: Date, now: Date, clock: inout ClockState) {
    var base = deadline
    while active && base <= now {
      phase += 1
      if phase >= 8 {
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
