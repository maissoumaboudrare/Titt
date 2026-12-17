import EventKit
import IOKit.ps
import SwiftUI

let prefs = UserDefaults.standard
func battery() -> String {
  guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
    let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
  else { return "" }
  for item in list {
    if let d = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
      let n = d["Current Capacity"] as? Int
    {
      return (d["Is Charging"] as? Bool == true ? "⚡︎" : "") + "\(n)%"
    }
  }
  return ""
}
final class Model: ObservableObject {
  let store = EKEventStore()
  let media = Media()
  let activity = Activity()
  let shell = Shell()
  @Published var cycle = FocusCycle()
  init() {
    if let data = prefs.data(forKey: "timerSession"),
      let stored = try? JSONDecoder().decode(SessionState.self, from: data)
    {
      clock = stored.clock
      cycle = stored.cycle
      advance(Date())
    }
  }
  func persist() {
    if let data = try? JSONEncoder().encode(SessionState(clock: clock, cycle: cycle)) {
      prefs.set(data, forKey: "timerSession")
    }
  }
  func reset() {
    clock = ClockState()
    cycle = FocusCycle()
    finished = false
    persist()
  }
  func pomodoro() {
    cycle = FocusCycle(active: true)
    start(cycle.duration)
  }
  func advance(_ now: Date) {
    guard let deadline = clock.end else { return }
    if clock.tick(now) {
      if cycle.active { cycle.next(after: deadline, now: now, clock: &clock) }
      finished = !cycle.active
      NSSound(named: "Glass")?.play()
      persist()
    }
  }
  @Published var expanded = false
  @Published var pinned = false
  @Published var page = 0
  @Published var top: CGFloat = 34
  @Published var gap: CGFloat = 200
  @Published var events = [EKEvent]()
  @Published var agenda = "Connecte tes calendriers"
  @Published var charge = battery()
  @Published var files = prefs.stringArray(forKey: "files") ?? [] {
    didSet { prefs.set(files, forKey: "files") }
  }
  @Published var tasks = prefs.stringArray(forKey: "tasks") ?? [] {
    didSet { prefs.set(tasks, forKey: "tasks") }
  }
  @Published var clips = [String]()
  @Published var clock = ClockState()
  @Published var finished = false
  private var lastCopy = NSPasteboard.general.changeCount
  private var ticks = 0
  var resize: () -> Void = {}
  func show(_ open: Bool) {
    if !open { pinned = false }
    expanded = open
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
    if ticks % 5 == 1 { activity.update() }
    if media.enabled && (ticks % 4 == 0 || media.source == .integrated) { media.refresh() }
    if ticks % 60 == 0 {
      charge = battery()
      reload()
    }
    guard prefs.bool(forKey: "clips") else { return }
    let pb = NSPasteboard.general
    if prefs.bool(forKey: "clips"), lastCopy != pb.changeCount {
      lastCopy = pb.changeCount
      let types = pb.types?.map(\.rawValue) ?? []
      guard
        !types.contains(where: {
          $0.contains("Concealed") || $0.contains("Transient") || $0.contains("1password")
        })
      else { return }
      if let s = pb.string(forType: .string), !s.isEmpty, s.count < 10000 {
        clips.removeAll { $0 == s }
        clips.insert(s, at: 0)
        clips = Array(clips.prefix(15))
      }
    }
  }
  func connect() {
    if EKEventStore.authorizationStatus(for: .event) == .denied {
      NSWorkspace.shared.open(
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
      return
    }
    store.requestFullAccessToEvents { _, _ in DispatchQueue.main.async { self.reload() } }
  }
  func reload() {
    let status = EKEventStore.authorizationStatus(for: .event)
    guard status == .fullAccess else {
      events = []
      agenda = status == .denied ? "Accès refusé · Réglages" : "Connecte tes calendriers"
      return
    }
    let now = Date()
    let query = store.predicateForEvents(
      withStart: now, end: Calendar.current.date(byAdding: .day, value: 7, to: now)!, calendars: nil
    )
    events = store.events(matching: query).sorted { $0.startDate < $1.startDate }
    agenda = "Aucun événement sur 7 jours"
  }
  func add(_ u: URL) {
    guard u.isFileURL else { return }
    files.removeAll { $0 == u.path }
    files.insert(u.path, at: 0)
  }
}
