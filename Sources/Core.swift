import Foundation

struct ClockState {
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
