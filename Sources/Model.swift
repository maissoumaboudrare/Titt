import EventKit
import IOKit.ps
import SwiftUI
import UserNotifications

let prefs = UserDefaults.standard
let testing =
  CommandLine.arguments.contains("--smoke") || CommandLine.arguments.contains("--verify-launch")
func battery() -> BatteryReading? {
  guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
    let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
  else { return nil }
  for item in list {
    if let d = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
      let reading = BatteryReading(d)
    {
      return reading
    }
  }
  return nil
}
func restored<T: Decodable>(_ key: String, _ fallback: T) -> T {
  guard !testing, let data = prefs.data(forKey: key) else { return fallback }
  return (try? JSONDecoder().decode(T.self, from: data)) ?? fallback
}
func saveLocal<T: Encodable>(_ value: T, _ key: String) {
  if !testing, let data = try? JSONEncoder().encode(value) { prefs.set(data, forKey: key) }
}

final class Model: ObservableObject {
  @Published var book: Notebook = {
    let old = Notebook(testing ? "" : prefs.string(forKey: "note") ?? "")
    let saved = restored("notebook", old)
    return saved.notes.isEmpty ? old : saved
  }()
  { didSet { saveLocal(book, "notebook") } }
  var note: String {
    get { book.notes[book.index].text }
    set { book.notes[book.index].text = newValue }
  }
  let store = EKEventStore()
  let media = Media()
  let activity = Activity()
  let shell = Shell()
  let fileJobs = FileJobs()
  @Published var conversion = [URL]()
  @Published var dropMessage = ""
  func videoSaved(_ url: URL) {
    add(url)
    activity.post("Vidéo prête", priority: 5, page: 3)
  }
  @Published var cycle = FocusCycle()
  @Published var stopwatch = restored("stopwatch", Stopwatch()) {
    didSet { saveLocal(stopwatch, "stopwatch") }
  }
  @Published var alarms = restored("alarms", [Alarm]()) { didSet { saveLocal(alarms, "alarms") } }
  @Published var expanded = false
  @Published var pinned = false
  @Published var page = 0 { didSet { if oldValue != page && expanded { resize() } } }
  @Published var panelSize = CGSize(width: 740, height: 344)
  @Published var musicDetail: MusicDetail = .none {
    didSet { if expanded && page == 1 && musicDetail != oldValue { resize() } }
  }
  @Published var peeking = false {
    didSet { if peeking != oldValue && !expanded { resize() } }
  }
  @Published var keyStatus = ""
  @Published var top: CGFloat = 34
  @Published var gap: CGFloat = 200
  @Published var events = [EKEvent]()
  @Published var calendars = [EKCalendar]()
  @Published var selectedDate: Date?
  @Published var week = true
  @Published var eventDays = Set<Date>()
  @Published var datedTasks = restored("datedTasks", [DatedTask]()) {
    didSet { saveLocal(datedTasks, "datedTasks") }
  }
  @Published var excluded = Set(prefs.stringArray(forKey: "excludedCalendars") ?? [])
  @Published var agenda = "Connecte tes calendriers"
  @Published var power = battery()
  var charge: String { power?.label ?? "—" }
  @Published var files = prefs.stringArray(forKey: "files") ?? [] {
    didSet { prefs.set(files, forKey: "files") }
  }
  @Published var tray = [String]()
  @Published var favorites = Set(prefs.stringArray(forKey: "favorites") ?? []) {
    didSet { prefs.set(Array(favorites), forKey: "favorites") }
  }
  @Published var tasks = prefs.stringArray(forKey: "tasks") ?? [] {
    didSet { prefs.set(tasks, forKey: "tasks") }
  }
  @Published var completed = prefs.stringArray(forKey: "completed") ?? [] {
    didSet { prefs.set(completed, forKey: "completed") }
  }
  let focusAudio = FocusAudio()
  var openShelf: () -> Void = {}
  @Published var starred = Set<String>()
  @Published var clips = [String]() {
    didSet { if !starred.isEmpty { starred.formIntersection(clips) } }
  }
  @Published var clock = ClockState()
  @Published var finished = false
  private var lastCopy: Int?
  private var ticks = 0
  var resize: () -> Void = {}
  var preferences: (Int) -> Void = { _ in }
  var openEditor: (Bool) -> Void = { _ in }
  var refreshKeys: () -> Void = {}
  init() {
    guard !testing else { return }
    let stored = restored("timerSession", SessionState())
    clock = stored.clock
    cycle = stored.cycle
    advance(Date())
    focusAudio.update(self)
  }
  func persist() {
    focusAudio.update(self)
    saveLocal(SessionState(clock: clock, cycle: cycle), "timerSession")
  }
  func reset() {
    clock = ClockState()
    cycle = FocusCycle()
    finished = false
    persist()
  }
  func pomodoro() {
    cycle = FocusCycle(active: true, plan: FocusPlan(prefs))
    start(cycle.duration)
  }
  func alert(_ name: String) {
    activity.post(name, priority: 10, page: 4)
    if prefs.object(forKey: "sound") as? Bool ?? true { NSSound(named: "Glass")?.play() }
    guard !testing && prefs.bool(forKey: "notify") else { return }
    let content = UNMutableNotificationContent()
    content.title = "Titt · Focus"
    content.body = name
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
  }
  func advance(_ now: Date) {
    let expired = alarms.filter { $0.end <= now }
    if !expired.isEmpty {
      alarms.removeAll { $0.end <= now }
      expired.forEach { alert($0.name + " terminé") }
    }
    guard let deadline = clock.end else { return }
    if clock.tick(now) {
      if cycle.active { cycle.next(after: deadline, now: now, clock: &clock) }
      finished = !cycle.active
      alert(cycle.active ? cycle.name : "Minuteur terminé")
      persist()
    }
  }
  func updatePower() {
    let current = battery()
    if let message = current?.change(from: power) { activity.post(message, priority: 5, page: 9) }
    if current != power { power = current }
  }
  func show(_ open: Bool) {
    if !open { pinned = false }
    if expanded != open { expanded = open }
    if peeking { peeking = false }
    resize()
  }
  func start(_ n: Int) {
    finished = false
    clock.start(n)
    persist()
  }
  func tick() {
    ticks += 1
    advance(Date())
    if ticks % 8 == 1 && (prefs.bool(forKey: "watchDownloads") || prefs.bool(forKey: "watchBT")) {
      activity.update()
    }
    if media.enabled && (expanded || ticks % 6 == 0) { media.refresh() }
    if ticks % 60 == 0 {
      updatePower()
      reload()
    }
    guard prefs.bool(forKey: "clips") else {
      lastCopy = nil
      if !clips.isEmpty { clips = [] }
      return
    }
    let pb = NSPasteboard.general
    let count = pb.changeCount
    defer { lastCopy = count }
    guard let lastCopy, lastCopy != count, allowedClipboard(pb.types?.map(\.rawValue) ?? []) else {
      return
    }
    if let s = pb.string(forType: .string), !s.isEmpty, s.utf8.count < 100000 {
      clips.removeAll { $0 == s }
      clips.insert(s, at: 0)
      clips = Array(clips.prefix(50))
    }
  }
  func add(_ u: URL, temporary: Bool = false) {
    guard u.isFileURL else { return }
    if temporary {
      tray.removeAll { $0 == u.path }
      tray.insert(u.path, at: 0)
    } else {
      files.removeAll { $0 == u.path }
      files.insert(u.path, at: 0)
    }
  }
}
