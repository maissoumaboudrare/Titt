import AudioToolbox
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
  @StateObject var monitor = AudioMonitor()
  var devices: [Output] { monitor.devices }
  var current: AudioDeviceID { monitor.current }
  func update() { monitor.update() }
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
  }
}

final class AudioMonitor: ObservableObject {
  @Published var devices = [Output]()
  @Published var current: AudioDeviceID = 0
  @Published var volume: Float?
  private var volumeKey = Output.address(
    kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput)
  private lazy var changed: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.update()
  }
  private let properties = [
    kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice,
  ]
  init() {
    guard !testing else { return }
    for p in properties {
      var key = Output.address(p)
      AudioObjectAddPropertyListenerBlock(Output.system, &key, .main, changed)
    }
    update()
  }
  deinit {
    if !testing {
      for p in properties {
        var key = Output.address(p)
        AudioObjectRemovePropertyListenerBlock(Output.system, &key, .main, changed)
      }
      if current != 0 {
        AudioObjectRemovePropertyListenerBlock(current, &volumeKey, .main, changed)
      }
    }
  }
  func update() {
    devices = Output.list()
    let active = Output.active()
    if current != active {
      if current != 0 {
        AudioObjectRemovePropertyListenerBlock(current, &volumeKey, .main, changed)
      }
      current = active
      if current != 0 { AudioObjectAddPropertyListenerBlock(current, &volumeKey, .main, changed) }
    }
    var number: Float = 0
    var size = UInt32(MemoryLayout<Float>.size)
    var writable = DarwinBoolean(false)
    if current != 0, AudioObjectIsPropertySettable(current, &volumeKey, &writable) == noErr,
      writable.boolValue,
      AudioObjectGetPropertyData(current, &volumeKey, 0, nil, &size, &number) == noErr,
      (0...1).contains(number)
    {
      volume = number
    } else {
      volume = nil
    }
  }
  func set(_ v: Float) {
    var number = v
    guard current == Output.active(),
      AudioObjectSetPropertyData(
        current, &volumeKey, 0, nil, UInt32(MemoryLayout<Float>.size), &number) == noErr
    else {
      update()
      return
    }
    volume = number
  }
}
struct AudioControls: View {
  @StateObject var monitor = AudioMonitor()
  var body: some View {
    OutputPicker()
    if let v = monitor.volume {
      Slider(value: Binding(get: { v }, set: { monitor.set($0) }), in: 0...1) {
        Text("Volume de la sortie")
      }
      Text("\(Int((v*100).rounded())) %").monospacedDigit()
    } else {
      Text("Volume matériel indisponible sur cette sortie.").foregroundStyle(.secondary)
    }
    ForEach([Player.music, .spotify], id: \.self) { player in PlayerVolume(player: player) }
  }
}
struct PlayerVolume: View {
  let player: Player
  @ViewState var value: Double?
  @ViewState var status = ""
  var body: some View {
    HStack {
      Text(player.rawValue)
      if let v = value {
        Slider(value: Binding(get: { value ?? v }, set: { value = $0 }), in: 0...100) { editing in
          if !editing { control(value) }
        }
        Text("\(Int(v)) %").monospacedDigit()
      } else {
        Text(status).foregroundStyle(.secondary)
      }
      Spacer()
      Button("Lire le volume") { control(nil) }
    }
  }
  private func control(_ level: Double?) {
    guard let id = player.id,
      !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
    else {
      value = nil
      status = "Lecteur fermé"
      return
    }
    let command = level.map { "set sound volume to \(Int($0.rounded()))" } ?? ""
    runAppleScript(
      "tell application id \"\(id)\"\n\(command)\nreturn sound volume as integer\nend tell"
    ) { result in
      if let result, let number = Double(result), (0...100).contains(number) {
        value = number
        status = ""
      } else {
        value = nil
        status = "Volume inaccessible"
      }
    }
  }
}
