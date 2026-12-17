import Foundation

var n = 0
func check(_ value: Bool, _ what: String) {
  precondition(value, what)
  n += 1
}
var c = ClockState()
let t = Date(timeIntervalSince1970: 0)
check(c.label == "25:00", "initial")
c.start(65, now: t)
check(c.label == "01:05", "padding")
check(!c.tick(t.addingTimeInterval(0.9)) && c.remaining == 65, "round up")
check(!c.tick(t.addingTimeInterval(60)) && c.remaining == 5, "tick")
check(c.tick(t.addingTimeInterval(150)) && c.remaining == 0, "wake")
check(!c.tick(t.addingTimeInterval(160)), "alert once")
c.start(0, now: t)
check(c.remaining == 1, "minimum")
check(cleanTitle("Nina Simone - Feeling Good - Deezer\n") == "Nina Simone - Feeling Good", "deezer")
check(cleanTitle("Deezer") == "", "idle")
check(cleanTitle("Éclipse | Deezer") == "Éclipse", "utf8")
check(meeting("Test https://us02web.zoom.us/j/234")?.host == "us02web.zoom.us", "zoom")
check(meeting("https://meet.google.com/xyz") != nil, "meet")
check(meeting("https://zoom.us.example.net/abc") == nil, "host")
check(meeting("http://zoom.us/j/123") == nil, "https")
print("\(n) checks passed")
