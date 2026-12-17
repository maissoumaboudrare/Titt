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
  }
  func tick() {
    ticks += 1
    if clock.end != nil {
      if clock.tick(Date()) {
        finished = true
        NSSound(named: "Glass")?.play()
      }
    }
    if ticks % 4 == 0 && media.enabled { media.refresh() }
    if ticks % 60 == 0 {
      charge = battery()
      reload()
    }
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
