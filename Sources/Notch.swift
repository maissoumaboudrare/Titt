import SwiftUI

struct NotchShape: Shape {
  var radius: CGFloat
  var animatableData: CGFloat {
    get { radius }
    set { radius = newValue }
  }
  func path(in r: CGRect) -> Path {
    let a = min(18, radius * 0.62, r.height / 3)
    let b = min(radius, (r.height - a) * 0.84)
    let w = r.width
    let h = r.height
    var p = Path()
    p.move(to: .zero)
    p.addLine(to: CGPoint(x: w, y: 0))
    p.addCurve(
      to: CGPoint(x: w - a, y: a), control1: CGPoint(x: w - a * 0.62, y: 0),
      control2: CGPoint(x: w - a, y: a * 0.38))
    p.addLine(to: CGPoint(x: w - a, y: h - b))
    p.addCurve(
      to: CGPoint(x: w - a - b, y: h), control1: CGPoint(x: w - a, y: h - b * 0.32),
      control2: CGPoint(x: w - a - b * 0.32, y: h))
    p.addLine(to: CGPoint(x: a + b, y: h))
    p.addCurve(
      to: CGPoint(x: a, y: h - b), control1: CGPoint(x: a + b * 0.32, y: h),
      control2: CGPoint(x: a, y: h - b * 0.32))
    p.addLine(to: CGPoint(x: a, y: a))
    p.addCurve(
      to: .zero, control1: CGPoint(x: a, y: a * 0.38), control2: CGPoint(x: a * 0.62, y: 0))
    p.closeSubpath()
    return p
  }
}

struct PanelSurface: View {
  let expanded: Bool
  @AppStorage("glass") var glass = false
  @Environment(\.accessibilityReduceTransparency) var opaque
  var body: some View {
    if glass && expanded && !opaque {
      ZStack {
        if #available(macOS 26, *) {
          Color.clear.glassEffect(.regular.tint(Color.black.opacity(0.39)), in: Rectangle())
        } else {
          Rectangle().fill(.ultraThinMaterial)
        }
        LinearGradient(
          stops: [
            .init(color: .black, location: 0), .init(color: .black.opacity(0.88), location: 0.21),
            .init(color: .black.opacity(0.30), location: 1),
          ], startPoint: .top, endPoint: .bottom)
      }
    } else {
      Color.black
    }
  }
}
struct PlayingMark: View {
  let playing: Bool
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  var body: some View {
    Image(systemName: playing ? "waveform" : "music.note").font(.body.bold())
      .symbolEffect(
        .variableColor.iterative, options: .repeating,
        isActive: playing && !reduceMotion && !testing
      )
      .accessibilityLabel(playing ? "En lecture" : "Musique")
  }
}
struct Cover: View {
  let url: URL?
  let size: CGFloat
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.23).fill(
        LinearGradient(
          colors: [.indigo, .pink.opacity(0.88), .orange], startPoint: .topLeading,
          endPoint: .bottomTrailing))
      Image(systemName: "music.note").font(.system(size: size * 0.47, weight: .semibold))
        .foregroundStyle(.white)
      if let url {
        AsyncImage(url: url) { image in
          image.resizable().scaledToFill()
        } placeholder: {
          Color.clear
        }
      }
    }.frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.23))
  }
}

struct HomeMusic: View {
  @ObservedObject var media: Media
  let open: () -> Void
  var body: some View {
    GeometryReader { g in
      HStack(spacing: 12) {
        Button(action: open) {
          Cover(
            url: media.playback.artworkURL, size: min(110, g.size.height - 8, g.size.width * 0.38)
          )
          .overlay(alignment: .bottomTrailing) {
            Image(systemName: "music.note").font(.caption.bold()).frame(width: 24, height: 24)
              .background(.pink.gradient, in: RoundedRectangle(cornerRadius: 7)).offset(x: 4, y: 4)
          }
        }.buttonStyle(.plain)
        VStack(alignment: .leading, spacing: 4) {
          Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
              Text(
                media.playback.title.isEmpty
                  ? (media.track.isEmpty ? "Musique" : media.track) : media.playback.title
              )
              .font(.headline).lineLimit(1)
              Text(media.playback.album.isEmpty ? media.source.rawValue : media.playback.album)
                .lineLimit(1)
              if !media.playback.artist.isEmpty {
                Text(media.playback.artist).foregroundStyle(.secondary).lineLimit(1)
              }
            }
          }.buttonStyle(.plain)
          if !media.enabled && !media.source.usesSystemKeys {
            Button("Configurer", action: open).controlSize(.small)
          } else {
            HStack(spacing: 4) {
              icon("backward.fill", "Précédent") { media.perform(.previous) }.disabled(
                !media.can(.previous))
              icon(media.playback.playing == true ? "pause.fill" : "play.fill", "Lecture / pause") {
                media.perform(.toggle)
              }.disabled(!media.can(.toggle))
              icon("forward.fill", "Suivant") { media.perform(.next) }.disabled(!media.can(.next))
            }
          }
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
}
private func cpuSample() -> (UInt64, UInt64)? {
  var info = host_cpu_load_info()
  var count = mach_msg_type_number_t(
    MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
  let host = mach_host_self()
  defer { mach_port_deallocate(mach_task_self_, host) }
  let capacity = Int(count)
  let ok = withUnsafeMutablePointer(to: &info) { p in
    p.withMemoryRebound(to: integer_t.self, capacity: capacity) {
      host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
    }
  }
  guard ok == KERN_SUCCESS else { return nil }
  let (user, system, idle, nice) = info.cpu_ticks
  return (UInt64(user) + UInt64(system) + UInt64(nice), UInt64(idle))
}
struct Meters: View {
  let battery: Int?
  @ViewState var history = [Double]()
  @ViewState var previous: (UInt64, UInt64)?
  func sample() {
    guard !testing, let now = cpuSample() else { return }
    defer { previous = now }
    guard let last = previous, now.0 >= last.0, now.1 >= last.1 else { return }
    let busy = now.0 - last.0
    let total = busy + (now.1 - last.1)
    if total > 0 { history = Array((history + [Double(busy) / Double(total)]).suffix(40)) }
  }
  var body: some View {
    HStack(spacing: 7) {
      meter("cpu", .mint, history.last.map { Int(($0 * 100).rounded()) }, history).help(
        "Charge du processeur")
      meter("battery.75", .yellow, battery, battery.map { [Double($0) / 100] } ?? []).help(
        "Batterie du Mac")
    }.frame(maxHeight: 128).onAppear { sample() }
      .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in sample() }
  }
  func meter(_ symbol: String, _ color: Color, _ percent: Int?, _ values: [Double]) -> some View {
    VStack(spacing: 8) {
      HStack(spacing: 4) {
        Image(systemName: symbol).font(.caption)
        Spacer(minLength: 0)
        Text(percent.map { "\($0)%" } ?? "—").monospacedDigit().foregroundStyle(color).bold()
      }
      Divider()
      Canvas { context, size in
        guard let first = values.first else { return }
        var path = Path()
        path.move(to: .init(x: 0, y: size.height * (1 - first)))
        for (i, v) in values.enumerated() {
          let x =
            values.count == 1 ? size.width : CGFloat(i) * size.width / CGFloat(values.count - 1)
          path.addLine(to: .init(x: x, y: size.height * (1 - v)))
        }
        context.stroke(path, with: .color(color), lineWidth: 1.6)
        path.addLine(to: .init(x: size.width, y: size.height))
        path.addLine(to: .init(x: 0, y: size.height))
        context.fill(
          path,
          with: .linearGradient(
            Gradient(colors: [color.opacity(0.4), color.opacity(0.04)]), startPoint: .zero,
            endPoint: .init(x: 0, y: size.height)))
      }
    }.padding(9).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
  }
}

struct DialTimer: View {
  @ObservedObject var m: Model
  let toggle: () -> Void
  @ViewState var pause = false
  @ViewState var initial: Int?
  var body: some View {
    VStack(spacing: 13) {
      HStack {
        ForEach([false, true], id: \.self) { rest in
          Button(rest ? "Pause" : "Focus") {
            pause = rest
            m.reset()
            let plan = FocusPlan(prefs)
            m.clock.remaining = (rest ? plan.short : plan.work) * 60
            m.persist()
          }.buttonStyle(.plain).padding(.horizontal, 13).padding(.vertical, 5)
            .foregroundStyle(rest == pause ? .orange : .white.opacity(0.64))
            .background(
              rest == pause ? Color.orange.opacity(0.19) : Color.white.opacity(0.09), in: Capsule()
            )
            .disabled(m.clock.end != nil)
        }
      }
      if m.clock.end == nil && !m.cycle.active {
        HStack(spacing: 0) {
          ForEach(-10...10, id: \.self) { i in
            let minute = m.clock.remaining / 60 + i
            VStack(spacing: 5) {
              Text(minute % 5 == 0 && minute >= 0 ? "\(minute)" : " ").font(.system(size: 10))
                .fixedSize()
              Capsule().fill(
                i == 0 ? .white : i < 0 && minute >= 0 ? Color.orange : Color.white.opacity(0.2)
              ).frame(width: i == 0 ? 3 : 1.5, height: i == 0 ? 19 : 12)
            }.frame(maxWidth: .infinity, alignment: .top)
          }
        }.frame(height: 36).contentShape(Rectangle()).gesture(
          DragGesture(minimumDistance: 1).onChanged { v in
            if initial == nil { initial = m.clock.remaining / 60 }
            let next = min(180, max(1, (initial ?? 25) - Int(v.translation.width / 10)))
            if m.clock.remaining != next * 60 {
              m.clock.remaining = next * 60
              m.finished = false
              NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
          }.onEnded { _ in
            initial = nil
            m.persist()
          }
        ).help("Glisser horizontalement pour régler les minutes")
      }
      HStack(spacing: 8) {
        Button(action: toggle) {
          Image(systemName: m.clock.end == nil ? "play.fill" : "pause.fill").frame(
            width: 32, height: 32
          )
          .foregroundStyle(.orange).background(.orange.opacity(0.16), in: Circle())
        }.buttonStyle(.plain)
        icon("xmark", "Réinitialiser") { m.reset() }.background(.white.opacity(0.09), in: Circle())
        Text(m.clock.label).font(
          .system(size: m.clock.end == nil ? 20 : 30, weight: .semibold, design: .rounded)
        )
        .foregroundStyle(.orange).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        .contentTransition(.numericText(countsDown: true)).onTapGesture { m.page = 4 }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
struct RevealBlur: AnimatableModifier {
  var radius: Double
  var animatableData: Double {
    get { radius }
    set { radius = newValue }
  }
  func body(content: Content) -> some View { content.blur(radius: max(0, radius)) }
}
