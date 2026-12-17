import CoreAudio
import SwiftUI

struct Output: Identifiable {
  let id: AudioDeviceID
  let name: String
  static let system = AudioObjectID(kAudioObjectSystemObject)
  static func address(
    _ selector: AudioObjectPropertySelector,
    _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
  ) -> AudioObjectPropertyAddress {
    .init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
  }
  static func active() -> AudioDeviceID {
    var key = address(kAudioHardwarePropertyDefaultOutputDevice)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    var id = AudioDeviceID(0)
    AudioObjectGetPropertyData(system, &key, 0, nil, &size, &id)
    return id
  }
  static func list() -> [Output] {
    var key = address(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &key, 0, nil, &size) == noErr, size > 0 else {
      return []
    }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(system, &key, 0, nil, &size, &ids) == noErr else { return [] }
    return ids.compactMap { id in
      var streams = address(kAudioDevicePropertyStreams, kAudioDevicePropertyScopeOutput)
      var count: UInt32 = 0
      guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &count) == noErr, count > 0 else {
        return nil
      }
      var nameKey = address(kAudioObjectPropertyName)
      var name: Unmanaged<CFString>?
      var len = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
      guard AudioObjectGetPropertyData(id, &nameKey, 0, nil, &len, &name) == noErr, let name else {
        return nil
      }
      return Output(id: id, name: name.takeRetainedValue() as String)
    }
  }
  func select() -> Bool {
    var key = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
    var device = id
    return AudioObjectSetPropertyData(
      Self.system, &key, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &device) == noErr
  }
}
struct OutputPicker: View {
  @ViewState var devices = [Output]()
  @ViewState var current: AudioDeviceID = 0
  func update() {
    devices = Output.list()
    current = Output.active()
  }
  var body: some View {
    Menu {
      ForEach(devices) { d in
        Button((current == d.id ? "✓  " : "") + d.name) {
          if !d.select() { NSSound.beep() }
          update()
        }
      }
      Divider()
      Button("Actualiser") { update() }
      Button("Réglages Son") {
        NSWorkspace.shared.open(
          URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension")!)
      }
    } label: {
      Label(
        devices.first { $0.id == current }?.name ?? "Sortie audio", systemImage: "speaker.wave.2"
      ).lineLimit(1)
    }
    .onAppear { update() }.onReceive(Timer.publish(every: 4, on: .main, in: .common).autoconnect())
    { _ in update() }
  }
}
