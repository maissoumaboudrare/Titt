import SwiftUI

struct FocusView: View {
  @ObservedObject var m: Model
  let toggle: () -> Void
  @AppStorage("focusPanel") var panel = 0
  @ViewState var minutes = 10
  @ViewState var name = ""
  var body: some View {
    HStack {
      VStack(spacing: 10) {
        Picker("Outil", selection: $panel) {
          Text("Focus").tag(0)
          Text("Chrono").tag(1)
          Text("Minuteurs").tag(2)
        }.labelsHidden().pickerStyle(.segmented)
        switch panel {
        case 1:
          TimelineView(.periodic(from: Date(), by: m.stopwatch.started == nil ? 60 : 0.1)) {
            context in
            Text(Stopwatch.label(m.stopwatch.elapsed(at: context.date))).font(.largeTitle)
              .monospacedDigit().foregroundStyle(.mint)
          }
          HStack {
            Button(m.stopwatch.started == nil ? "Démarrer" : "Pause") { m.stopwatch.toggle() }
            Button("Tour") { m.stopwatch.lap() }.disabled(m.stopwatch.started == nil)
            Button("Effacer") { m.stopwatch = Stopwatch() }
          }
          ScrollView {
            ForEach(m.stopwatch.laps.indices.reversed(), id: \.self) { i in
              Text("Tour \(i+1)   " + Stopwatch.label(m.stopwatch.laps[i])).monospacedDigit()
            }
          }
        case 2:
          HStack {
            TextField("Nom", text: $name)
            Stepper("\(minutes) min", value: $minutes, in: 1...1440).fixedSize()
            icon("plus", "Démarrer un minuteur") {
              m.alarms.append(
                Alarm(
                  name: name.isEmpty ? "Minuteur" : name,
                  end: Date().addingTimeInterval(Double(minutes * 60))))
              name = ""
            }
          }
          ScrollView {
            ForEach(m.alarms.sorted { $0.end < $1.end }) { alarm in
              HStack {
                Text(alarm.name).lineLimit(1)
                Spacer()
                Text(alarm.end, style: .timer).monospacedDigit()
                icon("xmark", "Annuler") { m.alarms.removeAll { $0.id == alarm.id } }
              }
            }
          }
        default:
          Text(m.cycle.active ? m.cycle.name : "Minuteur").foregroundStyle(.secondary)
          Text(m.finished ? "Terminé" : m.clock.label).font(
            .system(size: 36, weight: .semibold, design: .rounded)
          ).monospacedDigit().foregroundStyle(.mint)
          HStack {
            Button(m.clock.end == nil ? "Démarrer" : "Pause", action: toggle)
            Button("Réinitialiser") { m.reset() }
          }
          HStack {
            ForEach([5, 15, 25, 50], id: \.self) { n in
              Button("\(n) min") {
                m.reset()
                m.start(n * 60)
              }
            }
          }.controlSize(.small)
          HStack {
            Button("Pomodoro · \(FocusPlan(prefs).count) cycles") { m.pomodoro() }
            icon("slider.horizontal.3", "Durées") { m.preferences(7) }
          }
        }
      }.tile()
      Tasks(m: m)
    }
  }
}
