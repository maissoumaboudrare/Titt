import IOBluetooth
import SQLite3
import SwiftUI
import UniformTypeIdentifiers

final class Shell: ObservableObject {
  @Published var text = "Saisis une commande zsh. Entrée pour lancer."
  @Published var draft = ""
  @Published var cwd = FileManager.default.homeDirectoryForCurrentUser
  @Published var process: Process?
  func run() {
    let cmd = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard process == nil, !cmd.isEmpty else { return }
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = ["-f", "-c", cmd]
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = pipe
    p.standardError = pipe
    p.currentDirectoryURL = cwd
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
    p.environment = env
    do { try p.run() } catch {
      text = error.localizedDescription
      return
    }
    draft = ""
    text = "❯ \(cmd)\n"
    process = p
    DispatchQueue.global(qos: .utility).async {
      let stream = pipe.fileHandleForReading
      var pending = Data()
      var last = Date()
      func flush() {
        let chunk = String(decoding: pending, as: UTF8.self)
        pending.removeAll()
        DispatchQueue.main.async {
          if self.process === p { self.text = String((self.text + chunk).suffix(24000)) }
        }
      }
      while let bytes = try? stream.read(upToCount: 4096), !bytes.isEmpty {
        pending.append(bytes)
        if pending.count > 48000 { pending = Data(pending.suffix(24000)) }
        if Date().timeIntervalSince(last) > 0.12 {
          flush()
          last = Date()
        }
      }
      flush()
      p.waitUntilExit()
      DispatchQueue.main.async {
        if self.process === p {
          self.text += "\n↳ \(p.terminationStatus)"
          self.process = nil
        }
      }
    }
  }
  func stop() { if let p = process, p.isRunning { p.terminate() } }
}
struct Console: View {
  @ObservedObject var shell: Shell
  var body: some View {
    VStack {
      HStack {
        Button(shell.cwd.lastPathComponent) {
          let picker = NSOpenPanel()
          picker.canChooseDirectories = true
          picker.canChooseFiles = false
          picker.begin { if $0 == .OK, let url = picker.url { shell.cwd = url } }
        }.help(shell.cwd.path)
        Text("zsh · commande indépendante").foregroundStyle(.secondary)
        Spacer()
        if shell.process != nil {
          Button("Arrêter") { shell.stop() }
        } else {
          Button("Effacer") { shell.text = "" }
        }
      }
      ScrollViewReader { proxy in
        ScrollView {
          Text(shell.text).textSelection(.enabled).font(.system(.caption, design: .monospaced))
            .frame(maxWidth: .infinity, alignment: .leading)
          Color.clear.frame(height: 1).id("end")
        }.onChange(of: shell.text) { _, _ in proxy.scrollTo("end") }
      }
      HStack {
        Text("❯").foregroundStyle(.mint)
        TextField("Commande locale", text: $shell.draft).textFieldStyle(.plain).onSubmit {
          shell.run()
        }.disabled(shell.process != nil)
        icon("return", "Exécuter") { shell.run() }.disabled(shell.process != nil)
      }
    }.tile()
  }
}

struct RecentMessage: Identifiable {
  let id: Int64, contact: String, body: String, mine: Bool
}
func readMessages(_ url: URL) throws -> [RecentMessage] {
  var db: OpaquePointer?
  defer { sqlite3_close(db) }
  guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
    throw CocoaError(.fileReadNoPermission)
  }
  var stmt: OpaquePointer?
  defer { sqlite3_finalize(stmt) }
  let sql =
    "SELECT m.ROWID,h.id,m.text,m.is_from_me FROM message m JOIN handle h ON h.ROWID=m.handle_id WHERE m.service='iMessage' AND m.text IS NOT NULL AND m.text<>'' AND NOT EXISTS (SELECT 1 FROM chat_message_join j JOIN chat c ON c.ROWID=j.chat_id WHERE j.message_id=m.ROWID AND c.style=43) ORDER BY m.ROWID DESC LIMIT 25"
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
    throw CocoaError(.fileReadCorruptFile)
  }
  var items = [RecentMessage]()
  while true {
    let rc = sqlite3_step(stmt)
    if rc == SQLITE_DONE { break }
    guard rc == SQLITE_ROW else { throw CocoaError(.fileReadUnknown) }
    guard let h = sqlite3_column_text(stmt, 1), let t = sqlite3_column_text(stmt, 2) else {
      continue
    }
    items.append(
      .init(
        id: sqlite3_column_int64(stmt, 0), contact: String(cString: h), body: String(cString: t),
        mine: sqlite3_column_int(stmt, 3) == 1))
  }
  return items
}
struct Conversations: View {
  @ViewState var messages = [RecentMessage]()
  @ViewState var status = "Lecture locale facultative · 25 derniers textes individuels compatibles."
  @ViewState var to = ""
  @ViewState var draft = ""
  func reload() {
    let u = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
      "Library/Messages/chat.db")
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try readMessages(u) }
      DispatchQueue.main.async {
        switch result {
        case .success(let list):
          messages = list
          status = list.isEmpty ? "Aucun texte compatible." : ""
        case .failure:
          messages = []
          status =
            "Historique indisponible. macOS peut exiger l’accès complet au disque. Le brouillon reste disponible."
        }
      }
    }
  }
  var body: some View {
    HStack {
      VStack(alignment: .leading) {
        Button("Lire les messages récents") { reload() }
        if !status.isEmpty { Text(status).foregroundStyle(.secondary) }
        ScrollView {
          ForEach(messages) { msg in
            Button {
              to = msg.contact
            } label: {
              VStack(alignment: .leading) {
                Text(msg.contact).bold()
                Text((msg.mine ? "Moi · " : "") + msg.body).lineLimit(2).foregroundStyle(.secondary)
              }.frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
            Divider()
          }
        }
      }.tile()
      VStack(alignment: .leading) {
        TextField("Numéro ou adresse Apple", text: $to).textFieldStyle(.plain)
        Divider()
        TextEditor(text: $draft).scrollContentBackground(.hidden)
        Button("Continuer dans Messages") {
          var c = URLComponents()
          c.scheme = "sms"
          c.path = to.trimmingCharacters(in: .whitespaces)
          c.queryItems = [URLQueryItem(name: "body", value: draft)]
          if let url = c.url { NSWorkspace.shared.open(url) }
        }.disabled(to.isEmpty)
        Text("Envoi à confirmer dans Messages").font(.caption).foregroundStyle(.secondary)
      }.tile()
    }
  }
}
final class Activity: ObservableObject {
  @Published var downloads = [String]()
  @Published var devices = [String]()
  @Published var info = ""
  @Published var flash = ""
  var previous: Set<String>?
  var hide: DispatchWorkItem?
  var busy = false
  func update() {
    guard !busy else { return }
    let monitor = prefs.bool(forKey: "watchDownloads")
    let bt = prefs.bool(forKey: "watchBT")
    if !bt { devices = [] }
    if !monitor {
      downloads = []
      info = ""
    }
    guard bt || monitor else {
      previous = nil
      flash = ""
      return
    }
    busy = true
    DispatchQueue.global(qos: .utility).async {
      var names = [String]()
      var files = [String]()
      var error = ""
      if bt {
        names = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter {
          $0.isConnected()
        }.compactMap { $0.name }.sorted()
      }
      if monitor {
        do {
          let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
          files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter(
            downloadPartial
          ).sorted()
        } catch let e { error = e.localizedDescription }
      }
      DispatchQueue.main.async { [names, files, error] in
        defer { self.busy = false }
        guard monitor == prefs.bool(forKey: "watchDownloads"), bt == prefs.bool(forKey: "watchBT")
        else { return }
        let current = Set(names + files)
        if let old = self.previous, old != current {
          self.flash =
            current.subtracting(old).first ?? old.subtracting(current).first.map { "Fin · " + $0 }
            ?? ""
          self.hide?.cancel()
          let work = DispatchWorkItem { self.flash = "" }
          self.hide = work
          DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
        }
        self.previous = current
        self.devices = names
        self.downloads = files
        self.info = error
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
      VStack(alignment: .leading) {
        Toggle("Téléchargements en cours", isOn: $download).onChange(of: download) { _, _ in
          activity.update()
        }
        Text(activity.info).lineLimit(2)
        if download && activity.downloads.isEmpty {
          Text("Aucun fichier partiel détecté").foregroundStyle(.secondary)
        }
        ScrollView {
          ForEach(activity.downloads, id: \.self) { file in
            Label(file, systemImage: "arrow.down.circle").lineLimit(1)
          }
        }
      }.tile()
      VStack(alignment: .leading) {
        Toggle("Bluetooth et AirPods", isOn: $bluetooth).onChange(of: bluetooth) { _, _ in
          activity.update()
        }
        ScrollView {
          ForEach(Array(activity.devices.enumerated()), id: \.offset) { _, name in
            Label(
              name,
              systemImage: name.contains("AirPods") ? "airpods" : "dot.radiowaves.left.and.right")
          }
        }
        OutputPicker()
      }.tile()
    }
  }
}
