import EventKit
import SwiftUI

extension Model {
  func connect() {
    switch EKEventStore.authorizationStatus(for: .event) {
    case .denied, .restricted:
      NSWorkspace.shared.open(
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
    default:
      store.requestFullAccessToEvents { [weak self] _, _ in
        DispatchQueue.main.async { self?.reload() }
      }
    }
  }
  var upcoming: [EKEvent] {
    let now = Date()
    let range = agendaInterval(now, week: true)
    return events.filter { $0.endDate > now && $0.startDate < range.end }
  }
  func reload() {
    guard !testing else { return }
    let status = EKEventStore.authorizationStatus(for: .event)
    guard status == .fullAccess else {
      if !events.isEmpty { events = [] }
      if !calendars.isEmpty { calendars = [] }
      let message =
        status == .denied || status == .restricted
        ? "Accès refusé · Réglages" : "Connecte tes calendriers"
      if agenda != message { agenda = message }
      return
    }
    calendars = store.calendars(for: .event)
    let visible = calendars.filter { !excluded.contains($0.calendarIdentifier) }
    guard !visible.isEmpty else {
      events = []
      agenda = "Aucun calendrier visible"
      return
    }
    var ranges = [agendaInterval(Date(), week: true)]
    if let date = selectedDate {
      let selected = agendaInterval(date, week: week)
      if let range = ranges.first, range.intersects(selected) {
        ranges = [
          DateInterval(start: min(range.start, selected.start), end: max(range.end, selected.end))
        ]
      } else {
        ranges.append(selected)
      }
    }
    var seen = Set<String>()
    events = ranges.flatMap { range in
      store.events(
        matching: store.predicateForEvents(
          withStart: range.start, end: range.end, calendars: visible))
    }.filter {
      seen.insert($0.calendarItemIdentifier + "-" + String($0.startDate.timeIntervalSince1970))
        .inserted
    }
    .sorted { $0.startDate < $1.startDate }
    agenda = "Aucun événement"
    if let next = upcoming.first(where: { !$0.isAllDay && $0.startDate > Date() }),
      next.startDate.timeIntervalSinceNow <= 300,
      activity.lastMeeting != next.startDate
    {
      activity.lastMeeting = next.startDate
      activity.post(
        "Réunion dans \(Int(ceil(next.startDate.timeIntervalSinceNow/60))) min", priority: 8,
        page: 2)
    }
  }
}
struct CalendarFilter: View {
  @ObservedObject var m: Model
  var body: some View {
    if m.calendars.isEmpty { Button(m.agenda) { m.connect() } }
    ForEach(m.calendars, id: \.calendarIdentifier) { cal in
      Toggle(
        cal.title + " · " + (cal.source?.title ?? ""),
        isOn: Binding(
          get: { !m.excluded.contains(cal.calendarIdentifier) },
          set: { on in
            if on {
              m.excluded.remove(cal.calendarIdentifier)
            } else {
              m.excluded.insert(cal.calendarIdentifier)
            }
            prefs.set(Array(m.excluded), forKey: "excludedCalendars")
            m.reload()
          }))
    }
  }
}
private struct EventDraft: Identifiable {
  let id = UUID()
  let original: EKEvent?
  var title: String, notes: String, location: String, start: Date, end: Date, calendarID: String
  var allDay: Bool
  init(_ event: EKEvent?, _ model: Model) {
    original = event
    title = event?.title ?? ""
    notes = event?.notes ?? ""
    location = event?.location ?? ""
    let date = model.selectedDate ?? Date()
    start =
      event?.startDate
      ?? (Calendar.current.isDateInToday(date)
        ? Date().addingTimeInterval(3600)
        : Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date)
    end = event?.endDate ?? start.addingTimeInterval(3600)
    allDay = event?.isAllDay ?? false
    calendarID =
      event?.calendar.calendarIdentifier ?? model.store.defaultCalendarForNewEvents?
      .calendarIdentifier ?? model.calendars.first(where: { $0.allowsContentModifications })?
      .calendarIdentifier ?? ""
  }
}
private struct EventEditor: View {
  @ObservedObject var m: Model
  @ViewState var draft: EventDraft
  @ViewState private var removing = false
  @ViewState private var error = ""
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(draft.original == nil ? "Nouvel événement" : "Modifier l’événement").font(.title2.bold())
      Form {
        TextField("Titre", text: $draft.title)
        Picker("Calendrier", selection: $draft.calendarID) {
          ForEach(m.calendars.filter { $0.allowsContentModifications }, id: \.calendarIdentifier) {
            c in Text(c.title).tag(c.calendarIdentifier)
          }
        }.disabled(draft.original != nil)
        Toggle("Journée entière", isOn: $draft.allDay)
        DatePicker(
          "Début", selection: $draft.start,
          displayedComponents: draft.allDay ? [.date] : [.date, .hourAndMinute])
        DatePicker(
          draft.allDay ? "Fin exclue" : "Fin", selection: $draft.end,
          displayedComponents: draft.allDay ? [.date] : [.date, .hourAndMinute])
        TextField("Lieu ou lien", text: $draft.location)
        TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(2...5)
      }
      if !error.isEmpty { Text(error).foregroundStyle(.orange) }
      HStack {
        if draft.original != nil {
          Button("Supprimer", role: .destructive) { removing = true }
            .confirmationDialog(
              "Supprimer cet événement de son calendrier synchronisé ?", isPresented: $removing
            ) {
              Button("Supprimer l’événement", role: .destructive) { commit(true) }
            }
        }
        Spacer()
        Button("Annuler") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Enregistrer") { commit(false) }.keyboardShortcut(.defaultAction)
          .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.padding(22).frame(width: 490)
  }
  func commit(_ remove: Bool) {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess,
      let calendar = m.store.calendar(withIdentifier: draft.calendarID),
      calendar.allowsContentModifications
    else {
      error = "Calendrier non modifiable."
      return
    }
    let event = draft.original ?? EKEvent(eventStore: m.store)
    if draft.original != nil {
      guard !event.hasRecurrenceRules, !event.hasAttendees, !event.isDetached,
        m.store.event(withIdentifier: event.eventIdentifier) != nil
      else {
        error = "Événement modifié ou indisponible. Actualise le calendrier."
        return
      }
    }
    do {
      if remove {
        try m.store.remove(event, span: .thisEvent)
      } else {
        let start = draft.allDay ? Calendar.current.startOfDay(for: draft.start) : draft.start
        var end = draft.allDay ? Calendar.current.startOfDay(for: draft.end) : draft.end
        if draft.allDay && end == start {
          end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        }
        guard start < end else {
          error = "La fin doit suivre le début."
          return
        }
        event.calendar = calendar
        event.title = draft.title
        event.location = draft.location
        event.notes = draft.notes
        event.isAllDay = draft.allDay
        event.startDate = start
        event.endDate = end
        try m.store.save(event, span: .thisEvent)
      }
      m.reload()
      dismiss()
    } catch {
      if draft.original != nil { _ = event.refresh() }
      self.error = error.localizedDescription
    }
  }
}
struct AgendaView: View {
  @ObservedObject var m: Model
  let compact: Bool
  @ViewState private var draft: EventDraft?
  var day: Date { m.selectedDate ?? Date() }
  var displayed: [EKEvent] {
    guard !compact else { return m.upcoming }
    let range = agendaInterval(day, week: m.week)
    return m.events.filter { overlaps($0.startDate, $0.endDate, range) }
  }
  func navigate(_ amount: Int) {
    m.selectedDate = Calendar.current.date(
      byAdding: .day, value: amount * (m.week ? 7 : 1), to: day)
    m.reload()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 5) {
        if !compact { icon("chevron.left", "Précédent") { navigate(-1) } }
        Text(
          (compact ? Date() : day).formatted(
            .dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(
              Locale(identifier: "fr_FR")))
        )
        .bold().foregroundStyle(.mint).lineLimit(1)
        if !compact {
          icon("chevron.right", "Suivant") { navigate(1) }
          Button("Aujourd’hui") {
            m.selectedDate = nil
            m.reload()
          }.controlSize(.small)
          Picker("Période", selection: $m.week) {
            Text("Jour").tag(false)
            Text("7 jours").tag(true)
          }
          .labelsHidden().pickerStyle(.segmented).frame(width: 125).onChange(of: m.week) {
            m.reload()
          }
        }
        Spacer()
        if !compact {
          Menu {
            CalendarFilter(m: m)
          } label: {
            Image(systemName: "line.3.horizontal.decrease")
          }.fixedSize()
          icon("arrow.clockwise", "Actualiser") { m.reload() }
          icon("plus", "Nouvel événement") {
            m.pinned = true
            draft = EventDraft(nil, m)
          }
          .disabled(!m.calendars.contains { $0.allowsContentModifications })
        }
        icon("arrow.up.right", "Calendrier") {
          if compact { m.page = 2 } else { NSWorkspace.shared.open(URL(string: "ical://")!) }
        }
      }
      if EKEventStore.authorizationStatus(for: .event) != .fullAccess || testing {
        Button(m.agenda) { m.connect() }
        Text("Comptes configurés dans Calendrier sur ce Mac.").foregroundStyle(.secondary)
      } else if displayed.isEmpty {
        Text(m.agenda).foregroundStyle(.secondary)
      } else {
        ScrollView {
          LazyVStack(spacing: 9) {
            ForEach(Array(displayed.enumerated()), id: \.offset) { _, e in
              HStack {
                Capsule().fill(Color(nsColor: e.calendar.color)).frame(width: 3, height: 34)
                VStack(alignment: .leading) {
                  Text(e.title ?? "Événement").bold().lineLimit(1)
                  Text(
                    e.startDate.formatted(
                      date: .abbreviated, time: e.isAllDay ? .omitted : .shortened)
                  ).foregroundStyle(.secondary)
                }
                Spacer()
                if !compact, !e.isAllDay, e.startDate > Date(),
                  e.startDate.timeIntervalSinceNow <= 3600
                {
                  Text(e.startDate, style: .timer).monospacedDigit().foregroundStyle(.mint)
                }
                if let url = meeting(
                  [e.url?.absoluteString, e.notes, e.location].compactMap { $0 }.joined(
                    separator: " "))
                {
                  Link("Rejoindre", destination: url)
                }
                if !compact && e.calendar.allowsContentModifications && !e.hasRecurrenceRules
                  && !e.hasAttendees && !e.isDetached
                {
                  icon("pencil", "Modifier") {
                    m.pinned = true
                    draft = EventDraft(e, m)
                  }
                }
              }
            }
          }
        }
      }
    }.tile().sheet(item: $draft) { item in EventEditor(m: m, draft: item) }
  }
}
