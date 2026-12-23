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
let migration = try JSONDecoder().decode(
  FocusCycle.self, from: Data(#"{"active":true,"phase":3}"#.utf8))
check(migration.duration == 300, "0.2 prefs")
var plan = FocusPlan()
plan.count = 2
plan.work = 1
plan.short = 2
plan.long = 3
var custom = FocusCycle(active: true, plan: plan)
check(custom.duration == 60, "custom work")
custom.next(after: t, now: t, clock: &timer)
check(timer.remaining == 120, "custom break")
custom.next(after: timer.end!, now: t.addingTimeInterval(185), clock: &timer)
check(custom.duration == 180 && timer.remaining == 175, "wake custom")
custom.next(after: timer.end!, now: t.addingTimeInterval(600), clock: &timer)
check(!custom.active, "custom end")
var sw = Stopwatch()
sw.toggle(t)
sw.lap(t.addingTimeInterval(1))
sw.toggle(t.addingTimeInterval(7))
check(sw.laps == [1] && sw.elapsed(at: t.addingTimeInterval(60)) == 7, "pause")
sw.toggle(t.addingTimeInterval(100))
check(sw.elapsed(at: t.addingTimeInterval(110)) == 17, "resume")
check(Stopwatch.label(3693.4) == "01:01:33.4", "chrono")
let sw2 = try JSONDecoder().decode(Stopwatch.self, from: JSONEncoder().encode(sw))
check(sw2.laps == sw.laps && sw2.started == sw.started, "chrono restart")
let alarm = Alarm(name: "T", end: t.addingTimeInterval(5))
check(alarm.remaining(t) == 5 && alarm.remaining(t.addingTimeInterval(7)) == 0, "parallel timer")
var queue = NoticeQueue()
let low = Notice(text: "a", priority: 1, page: 9)
let high = Notice(text: "b", priority: 9, page: 4)
queue.insert(low)
queue.insert(high)
queue.insert(low)
check(queue.pop() == high, "priority")
check(queue.pop() == low && queue.pop() == nil, "deduplicate")
for i in 0...100 { queue.insert(Notice(text: String(i), priority: i, page: 0)) }
check(queue.items.count == 25 && queue.items.first?.text == "100", "bounded")
func power(_ n: Int, _ charging: Bool = false) -> BatteryReading? {
  BatteryReading([
    "Type": "InternalBattery", "Current Capacity": n, "Max Capacity": 200, "Is Charging": charging,
  ])
}
check(BatteryReading([:]) == nil, "no battery")
check(power(-1) == nil && power(201) == nil, "bad battery")
check(power(100)?.percent == 50, "capacity")
check(power(100, true)?.change(from: power(100)) == "Secteur", "charger")
check(power(90)?.change(from: power(92)) == nil, "quiet")
check(power(40)?.change(from: power(50)) == "Batterie faible", "low")
check(power(200, true)?.change(from: power(198, true)) == "Chargé", "full")
check(EarbudCharge([:]) == nil, "unknown levels")
check(
  EarbudCharge(["device_batteryLevelLeft": "-1%", "device_batteryLevelRight": "101%"]) == nil,
  "invalid levels")
let sample = Data(
  #"{"SPBluetoothDataType":[{"device_connected":[{"Sample":{"device_batteryLevelLeft":"72 %","device_batteryLevelCase":"0%"}}]}]}"#
    .utf8)
let buds = EarbudCharge.parse(sample)["Sample"]
check(buds?.left == 72 && buds?.right == nil && buds?.box == 0, "partial levels")
check(EarbudCharge.parse(Data()).isEmpty, "profiler denied")
var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "Europe/Paris")!
let date = cal.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 15))!
let day = agendaInterval(date, week: false, calendar: cal)
check(day.duration == 23 * 3600, "DST spring")
check(agendaInterval(date, week: true, calendar: cal).duration == 167 * 3600, "DST week")
check(
  overlaps(day.start.addingTimeInterval(-2), day.start.addingTimeInterval(10), day), "overnight")
check(!overlaps(day.start.addingTimeInterval(-1), day.start, day), "midnight end")
check(!overlaps(day.end, day.end.addingTimeInterval(10), day), "boundary")
check(overlaps(day.start, day.start, day), "instant")
check(allowedClipboard(["public.utf8-plain-text"]), "clipboard")
for name in [
  "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "1password",
  "AutoGeneratedType",
] {
  check(!allowedClipboard(["text", name]), "concealed")
}
let screens = [
  CGRect(x: 0, y: 0, width: 1512, height: 982), CGRect(x: -1920, y: 130, width: 1920, height: 1080),
  CGRect(x: 100, y: -900, width: 660, height: 900),
]
for screen in screens {
  for gap: CGFloat? in [nil, 178] {
    let g = NotchGeometry(screen: screen, gap: gap, safe: 33, width: 880, depth: 300)
    for open in [true, false] {
      let rect = g.frame(open)
      check(
        rect.midX == screen.midX && rect.maxY == screen.maxY && screen.contains(rect),
        "screen placement")
    }
    check(g.frame(false).width < g.frame(true).width, "compact")
    let preview = g.frame(false, peeking: true)
    check(preview.midX == screen.midX && preview.maxY == screen.maxY, "preview position")
    check(
      preview.width > g.frame(false).width && preview.width < g.frame(true).width
        && preview.height == g.top + 10, "preview geometry")
    check(g.frame(true, peeking: true) == g.frame(true), "expansion cancels preview")
  }
}
let hook = Data(
  #"{"hook_event_name":"Stop","session_id":"001122334455","prompt":"sensitive"}"#.utf8)
check(agentActivity(hook, agent: "Codex")?.id == "Codex · 22334455", "session label")
check(agentActivity(hook, agent: "Claude")?.text == "Terminé", "stop")
check(
  agentActivity(hook, agent: "Unknown") == nil && agentActivity(Data(), agent: "Codex") == nil,
  "invalid hook")
check(agentActivity(Data(repeating: 1, count: 70000), agent: "Claude") == nil, "oversize")
check(meeting("https://facetime.apple.com/join#abc") != nil, "FaceTime")
check(meeting("https://meet.google.com.evil.example/a") == nil, "invalid meet")
var cursor = ScriptCursor("C’est déjà l’été. Il fait beau ici.")
cursor.follow("C'est deja")
check(cursor.progress == 3, "French elision")
cursor.follow("C'est deja")
check(cursor.progress == 3, "duplicate partial result")
cursor.follow("C’est déjà l'été")
check(cursor.progress == 5, "accents")
cursor.follow("texte sans rapport")
check(cursor.progress == 5, "unrelated speech")
cursor.follow("Il fait beau ici")
check(cursor.fraction == 1, "end of script")
check(ScriptCursor("").fraction == 0, "empty script")

let video = try VideoLink(" https://videos.example/a.mp4?token=redacted ")
for raw in [
  "file:///tmp/1.mov", "ftp://host/movie.mp4", "http://host/example", "https://a@host/1.mp4",
  "data:video/mp4,abc", "",
] {
  check((try? VideoLink(raw)) == nil, "reject video URL")
}
check(
  !video.redirected(to: URL(string: "http://videos.example/m.mp4")!, from: nil), "https downgrade")
check(video.redirected(to: URL(string: "https://cdn.example/a")!, from: nil), "https redirect")
let videoResponse = { (code: Int, mime: String) in
  HTTPURLResponse(
    url: video.url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": mime])!
}
check((try? video.fileExtension(videoResponse(200, "video/mp4"))) == "mp4", "MIME")
check((try? video.fileExtension(videoResponse(200, "video/quicktime"))) == "mov", "MOV")
check((try? video.fileExtension(videoResponse(200, "text/html"))) == nil, "HTML")
check((try? video.fileExtension(videoResponse(404, "video/mp4"))) == nil, "HTTP status")
check(VideoLink.hasMediaHeader(Data([0, 0, 0, 32] + Array("ftyp".utf8))), "header")
check(
  !VideoLink.hasMediaHeader(Data("<html>..".utf8)) && !VideoLink.hasMediaHeader(Data()), "malformed"
)
check(!VideoLink.fileName(video.url, ext: "mp4").contains("token"), "discard parameters")
check(VideoTransfer(received: 1, expected: 4).fraction == 0.25, "progress")
check(VideoTransfer(received: 2, expected: -1).fraction == nil, "unknown progress")
check(VideoTransfer(received: 3, expected: 2).fraction == 1, "bounded progress")
for (start, end) in [(-1.0, 1.0), (1, 1), (2, 1), (0, 11), (.nan, 5), (1, .infinity)] {
  check((try? VideoCut(start: start, end: end, duration: 10)) == nil, "invalid trim")
}
check((try? VideoCut(start: 0, end: 10, duration: 10)) != nil, "whole clip")
for (x, y, expected) in [
  (0, 2, FileTarget.pocket), (360, 20, .pocket), (90, 100, .pocket), (360, 150, .airDrop),
  (610, 111, .convert), (700, 325, .pocket),
] {
  check(
    FileTarget.at(x: CGFloat(x), y: CGFloat(y), width: 720, top: 34, height: 348) == expected,
    "drop hit test")
}

let grid = MonthGrid(date, calendar: cal)
check(grid.days.count == 42 && Set(grid.days).count == 42, "month cells")
check(cal.component(.weekday, from: grid.days[0]) == 2, "Monday")
check(grid.days.allSatisfy { cal.startOfDay(for: $0) == $0 }, "DST day starts")
check(grid.interval.contains(date), "selected day")
let midnightBefore = cal.date(byAdding: .day, value: -1, to: day.start)!
check(grid.markedDays([(midnightBefore, day.start)]) == [midnightBefore], "midnight excluded")
check(grid.markedDays([(midnightBefore, day.end)]) == [midnightBefore, day.start], "DST multi-day")
check(grid.markedDays([(date, date)]) == [day.start], "instant event")
check(
  grid.markedDays([
    (grid.interval.start.addingTimeInterval(-3600), grid.interval.end.addingTimeInterval(3600))
  ]).count == 42, "bounded days")
let agendaTask = DatedTask("  Lecture  ", on: date, calendar: cal)!
check(
  agendaTask.name == "Lecture" && agendaTask.matches(day.start, calendar: cal), "task name and day")
check(!agendaTask.matches(day.end, calendar: cal), "next day")
check(DatedTask("  ", on: date) == nil, "empty task")
let restoredTask = try JSONDecoder().decode(DatedTask.self, from: JSONEncoder().encode(agendaTask))
check(restoredTask == agendaTask, "task persistence")

for (label, expected) in [
  ("Lire", TransportButton.play), ("Next track", .next), ("Pause", .pause),
  ("Titre précédent", .previous), ("player_control_shuffle", .shuffle), ("Répéter", .repeatMode),
] {
  check(TransportButton(label) == expected, "desktop transport")
}
check(
  TransportButton("Lire cette playlist") == nil && TransportButton("Lecture recommandée") == nil,
  "no partial match")
var desktop = DesktopMetadata()
desktop.add("Autre", tag: "", link: URL(string: "https://www.deezer.com.invalid/track/1"))
check(desktop.title.isEmpty, "foreign song")
desktop.add("T", tag: "", link: URL(string: "https://www.deezer.com/fr/track/10"))
desktop.add("A", tag: "", link: URL(string: "https://www.deezer.com/artist/20"))
desktop.add("B", tag: "player_track_album", link: nil)
desktop.add("00:35", tag: "slider-counter-current", link: nil)
desktop.add("1:00:40", tag: "slider-counter-max", link: nil)
check(
  desktop.id == "10" && desktop.title == "T" && desktop.artist == "A" && desktop.album == "B",
  "desktop metadata")
check(desktop.elapsed == 35 && desktop.duration == 3640, "desktop progress")
for invalid in ["4:", "3:78", "3:1", "45", ":::", "-1:00"] {
  check(DesktopMetadata.seconds(invalid) == nil, "invalid time")
}

var layout = WidgetLayout([1, 0, 3, 7], "1.2,,nan,9")
check(layout.sizes == [1.2, 1, 1, 1.45], "safe widget ratios")
layout.move(from: 0, to: 3)
check(layout.columns == [0, 3, 7, 1] && layout.sizes.last == 1.2, "size follows widget")
check(WidgetLayout(layout.columns, layout.serialized).sizes == layout.sizes, "persist widget sizes")
for width: CGFloat in [640, 720, 1100] {
  for n in 0...4 {
    let w = WidgetLayout(Array(1..<(n + 1)), "").widths(width, split: 0.6)
    check(w.count == n && w.allSatisfy { $0 > 0 }, "positive widget sizes")
    if n > 0 { check(abs(w.reduce(0, +) + CGFloat(n - 1) - width) < 0.001, "no overflow") }
  }
}
check(seekPosition(50, 200, 120) == 30, "scrub")
check(seekPosition(-1, 200, 120) == 0, "scrub before start")
check(seekPosition(300, 200, 120) == 120, "scrub after end")
check(seekPosition(10, 0, 120) == 0, "zero width")
check(seekPosition(.nan, 200, 120) == 0, "invalid pointer")

let lyricTest = Lyrics("[ar:Artiste]\n[00:02.30][00:04.30]Bonjour\n[00:03.30]Monde\n[offset:+300]")!
check(lyricTest.lines.count == 3, "repeated timestamp")
check(lyricTest.current(1.0) == -1, "before first lyric")
check(lyricTest.current(2.1) == 0 && lyricTest.current(3.1) == 1, "offset")
check(lyricTest.current(5) == 2 && lyricTest.current(2.1) == 0, "rewind")
check(Lyrics("[00:99]invalid") == nil && Lyrics("plain") == nil, "invalid lyrics")
let decodedLyrics = try JSONDecoder().decode(Lyrics.self, from: JSONEncoder().encode(lyricTest))
check(decodedLyrics == lyricTest, "saved lyrics")
var bookTest = Notebook("ancien texte")
bookTest.add()
bookTest.notes[bookTest.index].text = "**Nouveau**"
let readBook = try JSONDecoder().decode(Notebook.self, from: JSONEncoder().encode(bookTest))
check(readBook.notes[readBook.index].text == "**Nouveau**", "selected note")
bookTest.remove()
bookTest.remove()
check(
  bookTest.notes.count == 1 && bookTest.notes[0].text == "ancien texte", "migration and last note")
print("\(n) checks passed")
