import CoreAudio
import SwiftUI

@available(macOS 14.2, *)
final class OutputLevel: ObservableObject {
  @Published var active = false
  @Published var message = ""
  private var tap: AudioObjectID = 0
  private var device: AudioDeviceID = 0
  private var proc: AudioDeviceIOProcID?
  func start() {
    guard !testing, !active else { return }
    let spec = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
    spec.name = "Titt · Niveau de sortie"
    spec.isPrivate = true
    spec.muteBehavior = .unmuted
    guard AudioHardwareCreateProcessTap(spec, &tap) == noErr else {
      fail()
      return
    }
    var key = Output.address(kAudioTapPropertyFormat)
    var format = AudioStreamBasicDescription()
    var length = UInt32(MemoryLayout.size(ofValue: format))
    guard AudioObjectGetPropertyData(tap, &key, 0, nil, &length, &format) == noErr,
      format.mFormatID == kAudioFormatLinearPCM,
      format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
      format.mBitsPerChannel == 32
    else {
      fail()
      return
    }
    let config: [String: Any] = [
      kAudioAggregateDeviceUIDKey: UUID().uuidString,
      kAudioAggregateDeviceNameKey: "Titt · Niveau",
      kAudioAggregateDeviceIsPrivateKey: true,
      kAudioAggregateDeviceTapAutoStartKey: true,
      kAudioAggregateDeviceTapListKey: [
        [kAudioSubTapUIDKey: spec.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]
      ],
    ]
    _ = titt_meter_read()
    guard AudioHardwareCreateAggregateDevice(config as CFDictionary, &device) == noErr,
      AudioDeviceCreateIOProcID(device, titt_meter_proc(), nil, &proc) == noErr,
      AudioDeviceStart(device, proc) == noErr
    else {
      fail()
      return
    }
    message = ""
    active = true
  }
  private func fail() {
    stop()
    message = "Audio indisponible ou refusé"
  }
  func stop() {
    releaseAudio()
    active = false
  }
  private func releaseAudio() {
    if let proc {
      AudioDeviceStop(device, proc)
      AudioDeviceDestroyIOProcID(device, proc)
      self.proc = nil
    }
    if device != 0 {
      AudioHardwareDestroyAggregateDevice(device)
      device = 0
    }
    if tap != 0 {
      AudioHardwareDestroyProcessTap(tap)
      tap = 0
    }
  }
  deinit { releaseAudio() }
}
@available(macOS 14.2, *)
struct Visualizer: View {
  @StateObject private var meter = OutputLevel()
  @ViewState private var points = [CGFloat]()
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  var body: some View {
    HStack {
      icon(
        meter.active ? "stop.circle.fill" : "waveform.circle",
        "Mesurer le niveau sonore de toutes les apps du Mac, sans enregistrement"
      ) {
        if meter.active {
          meter.stop()
        } else {
          points = []
          meter.start()
        }
      }.foregroundStyle(meter.active ? Color.orange : .white)
      if meter.active {
        Canvas { context, size in
          for (i, p) in points.enumerated() {
            let h = max(1, p * size.height)
            context.fill(
              Path(
                roundedRect: CGRect(
                  x: CGFloat(i) * size.width / 30, y: (size.height - h) * 0.5, width: 3, height: h),
                cornerRadius: 1.5), with: .color(.mint))
          }
        }.frame(height: 22).onReceive(
          Timer.publish(every: reduceMotion ? 0.25 : 0.065, on: .main, in: .common).autoconnect()
        ) { _ in
          let peak = CGFloat(min(1, titt_meter_read()))
          points = Array((points + [sqrt(peak)]).suffix(30))
        }
      } else {
        Text(meter.message.isEmpty ? "Visualiser le son du Mac" : meter.message).font(.caption)
          .foregroundStyle(.secondary)
      }
    }.onDisappear { meter.stop() }
  }
}
