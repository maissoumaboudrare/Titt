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

var cycle = FocusCycle(active: true)
var timer = ClockState()
cycle.next(after: t, now: t, clock: &timer)
check(cycle.phase == 1 && timer.remaining == 300, "break")
cycle.next(after: timer.end!, now: t.addingTimeInterval(375), clock: &timer)
check(cycle.phase == 2 && timer.remaining == 1425, "wake during focus")
cycle.next(after: timer.end!, now: t.addingTimeInterval(5400), clock: &timer)
check(cycle.phase == 7 && timer.remaining == 900, "long break")
cycle.next(after: timer.end!, now: t.addingTimeInterval(6500), clock: &timer)
check(!cycle.active && timer.end == nil, "cycle end")
timer.start(111, now: t)
let encoded = try JSONEncoder().encode(SessionState(clock: timer, cycle: cycle))
let restored = try JSONDecoder().decode(SessionState.self, from: encoded)
check(restored.clock.end == t.addingTimeInterval(111), "restart")
check(tabOrder("2,2,4,0,-1,bad", count: 4) == [2, 0, 1, 3], "order migration")
check(tabOrder("", count: 13).count == 13, "tabs")
check(remainingTime(.nan) == "--:--", "invalid media")
check(remainingTime(93.7) == "1:33", "media seconds")
check(downloadPartial("a.crdownload"), "chrome")
check(downloadPartial("a.download"), "safari")
check(!downloadPartial("a.download.pdf"), "ready")
check(agentDecision(nil) == "{}", "no automatic decision")
for choice in [true, false] {
  let result =
    try JSONSerialization.jsonObject(with: Data(agentDecision(choice).utf8)) as! [String: Any]
  let body = result["hookSpecificOutput"] as! [String: Any]
  check(body["hookEventName"] as? String == "PermissionRequest", "hook name")
  check(
    (body["decision"] as! [String: String])["behavior"] == (choice ? "allow" : "deny"),
    "hook decision")
}
check(meeting("https://zoom.us@fake.invalid/") == nil, "confusable url")
check(meeting("https://teams.microsoft.com/l/meetup-join/1") != nil, "teams")
print("\(n) checks passed")
