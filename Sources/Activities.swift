import IOBluetooth
import SwiftUI

final class Activity: ObservableObject {
  @Published var downloads = [String]()
  @Published var devices = [String]()
  @Published var charges = [String: EarbudCharge]()
  @Published var sizes = [String: String]()
  @Published var info = ""
  @Published var bluetoothStatus = ""
  @Published var current: Notice?
  @Published var sessions: [String: String] = [:]
  var lastMeeting: Date?
  var flash: String { current?.text ?? "" }
  private var knownDevices: Set<String>?
  private var knownFiles: Set<String>?
  private var queue = NoticeQueue()
  private var hide: DispatchWorkItem?
  private var busy = false
  private var reading = false
  private var watcher: DispatchSourceFileSystemObject?
  private var refresh: DispatchWorkItem?
  private let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
  func post(_ text: String, priority: Int = 3, page: Int = 9) {
    guard !prefs.bool(forKey: "quiet") else { return }
    let item = Notice(text: text, priority: priority, page: page)
    guard current != item else { return }
    queue.insert(item)
    if current == nil {
      presentNext()
    } else if let current, priority > current.priority {
      queue.insert(current)
      presentNext()
    }
  }
  private func presentNext() {
    hide?.cancel()
    current = queue.pop()
    guard current != nil else { return }
    let work = DispatchWorkItem { [weak self] in self?.presentNext() }
    hide = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
  }
  private func watchFolder() {
    guard watcher == nil else { return }
    let fd = open(folder.path, O_EVTONLY | O_CLOEXEC)
    guard fd >= 0 else { return }
    let source = DispatchSource.makeFileSystemObjectSource(
      fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
    source.setEventHandler { [weak self] in
      guard let self else { return }
      self.refresh?.cancel()
      let work = DispatchWorkItem { [weak self] in self?.update() }
      self.refresh = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }
    source.setCancelHandler { close(fd) }
    watcher = source
    source.resume()
  }
  deinit {
    watcher?.cancel()
    refresh?.cancel()
    hide?.cancel()
  }
  func update() {
    guard !testing else { return }
    let monitor = prefs.bool(forKey: "watchDownloads")
    let bt = prefs.bool(forKey: "watchBT")
    if !bt {
      knownDevices = nil
      if !devices.isEmpty { devices = [] }
      if !charges.isEmpty { charges = [:] }
    }
    if !monitor {
      watcher?.cancel()
      watcher = nil
      knownFiles = nil
      if !downloads.isEmpty {
        downloads = []
        sizes = [:]
      }
      if !info.isEmpty { info = "" }
    } else {
      watchFolder()
    }
    guard !busy, bt || monitor else { return }
    busy = true
    DispatchQueue.global(qos: .utility).async { [weak self, folder] in
      var names = [String]()
      var files = [String]()
      var bytes = [String: String]()
      var errorText = ""
      if bt {
        names = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter {
          $0.isConnected()
        }.compactMap { $0.name }.sorted()
      }
      if monitor {
        do {
          files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter(
            downloadPartial
          ).sorted()
          for f in files {
            if let values = try? folder.appendingPathComponent(f).resourceValues(forKeys: [
              .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey,
            ]),
              values.isRegularFile == true, values.isSymbolicLink != true,
              let size = values.fileSize
            {
              bytes[f] = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
            }
          }
        } catch { errorText = "Dossier Téléchargements inaccessible." }
      }
      DispatchQueue.main.async { [weak self, names, files, bytes, errorText] in
        guard let self else { return }
        self.busy = false
        guard monitor == prefs.bool(forKey: "watchDownloads"), bt == prefs.bool(forKey: "watchBT")
        else {
          self.update()
          return
        }
        if bt {
          let current = Set(names)
          if let old = self.knownDevices {
            for n in current.subtracting(old).sorted() { self.post("Connecté · " + n, priority: 4) }
            for n in old.subtracting(current).sorted() {
              self.post("Déconnecté · " + n, priority: 4)
              self.charges[n] = nil
            }
          }
          self.knownDevices = current
          if self.devices != names { self.devices = names }
        }
        if monitor {
          let current = Set(files)
          if let old = self.knownFiles, errorText.isEmpty {
            for f in current.subtracting(old).sorted() { self.post("Début · " + f) }
            for f in old.subtracting(current).sorted() { self.post("Fin ou arrêt · " + f) }
          }
          self.knownFiles = errorText.isEmpty ? current : nil
          if self.info != errorText { self.info = errorText }
          if self.downloads != files { self.downloads = files }
          if self.sizes != bytes { self.sizes = bytes }
        }
      }
    }
  }
  func readCharges() {
    guard !reading, prefs.bool(forKey: "watchBT"), !testing else { return }
    reading = true
    bluetoothStatus = "Lecture…"
    charges = [:]
    DispatchQueue.global(qos: .utility).async { [weak self] in
      let proc = Process()
      let pipe = Pipe()
      proc.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
      proc.arguments = ["SPBluetoothDataType", "-json", "-timeout", "8"]
      proc.standardOutput = pipe
      proc.standardError = FileHandle.nullDevice
      var result = [String: EarbudCharge]()
      do {
        try proc.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + 12) {
          if proc.isRunning { proc.terminate() }
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        if proc.terminationStatus == 0 { result = EarbudCharge.parse(data) }
      } catch {}
      DispatchQueue.main.async { [weak self, result] in
        guard let self else { return }
        self.reading = false
        guard prefs.bool(forKey: "watchBT") else {
          self.bluetoothStatus = ""
          return
        }
        self.charges = result.filter { self.devices.contains($0.key) }
        self.bluetoothStatus =
          self.charges.isEmpty
          ? "Niveaux non communiqués"
          : "Lecture à " + Date().formatted(date: .omitted, time: .shortened)
      }
    }
  }
}
struct Activities: View {
  @ObservedObject var activity: Activity
  @AppStorage("watchDownloads") var download = false
  @AppStorage("watchBT") var bluetooth = false
  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 9) {
        Toggle("Téléchargements en cours", isOn: $download).onChange(of: download) {
          activity.update()
        }
        if !activity.info.isEmpty { Text(activity.info).foregroundStyle(.orange) }
        if download && activity.downloads.isEmpty {
          Text("Aucun fichier partiel détecté").foregroundStyle(.secondary)
        }
        ScrollView {
          ForEach(activity.downloads, id: \.self) { file in
            HStack {
              Label(file, systemImage: "arrow.down.circle").lineLimit(1).truncationMode(.middle)
              Spacer()
              Text(activity.sizes[file] ?? "").font(.caption)
            }
          }
        }
        if let n = activity.current { Text(n.text).foregroundStyle(.mint).lineLimit(1) }
      }.tile()
      VStack(alignment: .leading, spacing: 8) {
        Toggle("Bluetooth et AirPods", isOn: $bluetooth).onChange(of: bluetooth) {
          activity.update()
        }
        if bluetooth {
          ScrollView {
            ForEach(Array(activity.devices.enumerated()), id: \.offset) { _, name in
              VStack(alignment: .leading) {
                Label(
                  name,
                  systemImage: name.contains("AirPods")
                    ? "airpods" : "dot.radiowaves.left.and.right")
                if let charge = activity.charges[name] {
                  Text(charge.label).font(.caption).foregroundStyle(.mint)
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
          }
          HStack {
            Button("Batteries") { activity.readCharges() }
            Text(activity.bluetoothStatus).font(.caption)
          }
        } else {
          Spacer()
        }
        OutputPicker()
      }.tile()
    }
  }
}
