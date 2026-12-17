import Darwin
import SwiftUI

/// A plain-text scrollback buffer. Terminal control sequences are discarded across read boundaries.
struct TerminalTranscript {
  private enum ParserState { case text, escape, sequence, controlString, stringEscape }
  private let capacity = 48_000
  private var state = ParserState.text
  private var bytes: [UInt8] = []

  var text: String { String(decoding: bytes.suffix(capacity), as: UTF8.self) }
  mutating func clear() { bytes.removeAll(keepingCapacity: true) }

  mutating func append(_ chunk: ArraySlice<UInt8>) {
    for byte in chunk {
      switch state {
      case .text:
        if byte == 27 {
          state = .escape
        } else if byte == 9 || byte == 10 || byte >= 32 && byte != 127 {
          bytes.append(byte)
        }
      case .escape:
        switch byte {
        case 91: state = .sequence
        case 93, 80, 94, 95: state = .controlString
        case 32...47: break
        default: state = .text
        }
      case .sequence:
        if byte == 27 { state = .escape }
        else if byte >= 64 && byte <= 126 { state = .text }
      case .controlString:
        if byte == 7 { state = .text }
        else if byte == 27 { state = .stringEscape }
      case .stringEscape:
        state = byte == 92 || byte == 7 ? .text : .controlString
      }
    }
    // Trim in batches so high-volume programs do not repeatedly copy the buffer.
    if bytes.count > capacity * 2 { bytes.removeFirst(bytes.count - capacity) }
  }
}

private final class TerminalSession {
  enum Update { case output(String), error(String), exit(String) }
  private let queue = DispatchQueue(label: "Titt.terminal", qos: .utility)
  private let pid: pid_t
  private let master: Int32
  private let receive: (TerminalSession, Update) -> Void
  private var input = Data()
  private var transcript = TerminalTranscript()
  private var readable: DispatchSourceRead?
  private var exited: DispatchSourceProcess?
  private var flushScheduled = false
  private var writeScheduled = false
  private var closing = false
  private var finished = false

  init(directory: URL, receive: @escaping (TerminalSession, Update) -> Void) throws {
    let allowed = ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "LC_CTYPE", "SHELL", "PATH"]
    var environment = ProcessInfo.processInfo.environment.filter { allowed.contains($0.key) }
    environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
    environment["TERM"] = "dumb"
    environment["PROMPT"] = "❯ "
    environment["PS1"] = "❯ "
    environment["HISTSIZE"] = "1000"
    environment["HISTFILE"] = ""
    environment["SAVEHIST"] = "0"
    let entries = environment.map { strdup("\($0.key)=\($0.value)") }
    defer { entries.forEach { free($0) } }
    guard entries.allSatisfy({ $0 != nil }) else { throw POSIXError(.ENOMEM) }
    var descriptor: Int32 = -1
    let child = (entries + [nil]).withUnsafeBufferPointer {
      titt_pty_start(directory.path, $0.baseAddress, &descriptor)
    }
    guard child > 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    pid = child
    master = descriptor
    self.receive = receive
  }

  func startReading() {
    queue.async { [self] in
      let reader = DispatchSource.makeReadSource(fileDescriptor: self.master, queue: self.queue)
      reader.setEventHandler { [weak self] in self?.readOutput() }
      reader.setCancelHandler { [master = self.master] in _ = Darwin.close(master) }
      self.readable = reader
      reader.resume()

      let exit = DispatchSource.makeProcessSource(identifier: self.pid, eventMask: .exit, queue: self.queue)
      exit.setEventHandler { [weak self] in self?.reap() }
      self.exited = exit
      exit.resume()
      self.reap()  // Also catch a shell that failed before the sources were registered.
    }
  }

  func send(_ bytes: Data, interrupt: Bool = false) {
    queue.async {
      guard !self.closing && !self.finished else { return }
      if interrupt { self.input.removeAll(keepingCapacity: true) }
      guard self.input.count + bytes.count <= 8_192 else {
        self.publish(.error("Le terminal reçoit trop d’entrées. Réessaie dans un instant."))
        return
      }
      self.input.append(bytes)
      self.writeInput()
    }
  }

  func clear() {
    queue.async {
      self.transcript.clear()
      self.publish(.output(""))
    }
  }

  func stop() {
    queue.sync {
      guard !closing && !finished else { return }
      closing = true
      titt_pty_hangup(master, pid)
      queue.asyncAfter(deadline: .now() + .milliseconds(500)) {
        // Keep the child unreaped until either this deadline or its exit event.
        guard !self.finished else { return }
        _ = kill(-self.pid, SIGKILL)
        _ = kill(self.pid, SIGKILL)
      }
    }
  }

  private func writeInput() {
    guard !closing && !finished, !input.isEmpty else { return }
    let written = input.withUnsafeBytes { Darwin.write(master, $0.baseAddress, $0.count) }
    if written > 0 {
      input.removeFirst(written)
    } else if written == -1 && errno != EAGAIN && errno != EINTR {
      input.removeAll()
      publish(.error("Entrée indisponible dans cette session."))
      return
    }
    if !input.isEmpty && !writeScheduled {
      writeScheduled = true
      queue.asyncAfter(deadline: .now() + .milliseconds(20)) {
        self.writeScheduled = false
        self.writeInput()
      }
    }
  }

  private func readOutput() {
    var chunk = [UInt8](repeating: 0, count: 8_192)
    // Bound a single event so a busy command does not starve writes or interruption.
    for _ in 0..<8 {
      let count = chunk.withUnsafeMutableBytes { Darwin.read(master, $0.baseAddress, $0.count) }
      if count < 0 && errno == EINTR { continue }
      guard count > 0 else {
        // EOF and EIO can both mean the terminal has no remaining slave holders.
        if count == 0 || count == -1 && errno == EIO {
          reap(readFinalOutput: false)
        }
        break
      }
      transcript.append(chunk.prefix(count))
      if !flushScheduled {
        flushScheduled = true
        queue.asyncAfter(deadline: .now() + .milliseconds(33)) {
          self.flushScheduled = false
          if !self.finished { self.publish(.output(self.transcript.text)) }
        }
      }
    }
  }

  private func reap(readFinalOutput: Bool = true) {
    guard !finished else { return }
    var status: Int32 = 0
    var child: pid_t
    repeat { child = waitpid(pid, &status, WNOHANG) } while child < 0 && errno == EINTR
    guard child == pid || child < 0 && errno == ECHILD else { return }
    finished = true
    if readFinalOutput { readOutput() }
    readable?.cancel()
    exited?.cancel()
    readable = nil
    exited = nil
    input.removeAll()
    publish(.output(transcript.text))
    let signal = status & 0x7f
    let code = (status >> 8) & 0xff
    if closing { publish(.exit("Session arrêtée.")) }
    else if signal != 0 { publish(.exit("Session terminée · signal \(signal).")) }
    else if code != 0 { publish(.exit("Session terminée · code \(code).")) }
    else { publish(.exit("Session terminée.")) }
  }

  private func publish(_ update: Update) {
    DispatchQueue.main.async { self.receive(self, update) }
  }
}

final class Shell: ObservableObject {
  @Published var text = ""
  @Published var draft = ""
  @Published var cwd = FileManager.default.homeDirectoryForCurrentUser
  @Published private(set) var running = false
  @Published private(set) var status = ""
  private var session: TerminalSession?

  func start() {
    guard session == nil else { return }
    do {
      let terminal = try TerminalSession(directory: cwd) { [weak self] terminal, update in
        guard let self, self.session === terminal else { return }
        switch update {
        case .output(let output): self.text = output
        case .error(let error): self.status = error
        case .exit(let message):
          self.status = message
          self.running = false
          self.session = nil
        }
      }
      session = terminal
      text = ""
      status = ""
      running = true
      terminal.startReading()
    } catch { status = "Terminal indisponible. \(error.localizedDescription)" }
  }

  func run() {
    guard !draft.utf8.contains(0), draft.utf8.count <= 1_000 else {
      status = "La ligne dépasse 1 000 octets ou contient un caractère nul."
      return
    }
    start()
    guard let session else { return }
    let line = draft.replacingOccurrences(of: "\r\n", with: "\n")
    draft = ""
    status = ""
    session.send(Data((line + "\n").utf8))
  }

  func history() { session?.send(Data("fc -l -20\n".utf8)) }
  func interrupt() { session?.send(Data([3]), interrupt: true) }
  func endInput() { session?.send(Data([4])) }
  func clear() {
    text = ""
    session?.clear()
  }
  func stop() { session?.stop() }
  deinit { session?.stop() }
}

struct Console: View {
  @ObservedObject var shell: Shell
  @FocusState private var inputFocused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        if shell.running {
          Text("zsh · Session locale").foregroundStyle(.secondary)
        } else {
          Button {
            let picker = NSOpenPanel()
            picker.canChooseDirectories = true
            picker.canChooseFiles = false
            picker.begin { if $0 == .OK, let url = picker.url { shell.cwd = url } }
          } label: {
            Label(shell.cwd.lastPathComponent, systemImage: "folder").lineLimit(1)
          }.help("Répertoire de départ · \(shell.cwd.path)")
        }
        Spacer()
        if shell.running {
          Button("Historique") { shell.history() }.help("Afficher les commandes zsh de cette session")
          Button("Ctrl+C") { shell.interrupt() }.help("Interrompre la commande")
          Button("Ctrl+D") { shell.endInput() }.help("Signaler la fin de l’entrée")
          Button("Fermer") { shell.stop() }
        } else {
          Button("Ouvrir zsh") { shell.start(); inputFocused = true }
        }
        Button {
          shell.clear()
        } label: {
          Image(systemName: "eraser")
        }.help("Effacer l’affichage").accessibilityLabel("Effacer l’affichage")
      }
      ScrollViewReader { proxy in
        ScrollView {
          Text(shell.text.isEmpty && !shell.running ? "Ouvre zsh pour démarrer." : shell.text)
            .textSelection(.enabled).font(.system(.caption, design: .monospaced))
            .frame(maxWidth: .infinity, alignment: .leading)
          Color.clear.frame(height: 1).id("terminal-end")
        }.onChange(of: shell.text) { _, _ in proxy.scrollTo("terminal-end", anchor: .bottom) }
      }
      if !shell.status.isEmpty {
        Text(shell.status).font(.caption).lineLimit(1).foregroundStyle(.secondary)
      }
      if shell.running {
        HStack {
          Text("❯").foregroundStyle(.mint)
          TextField("Commande ou saisie", text: $shell.draft)
            .textFieldStyle(.plain)
            .font(.system(.body, design: .monospaced))
            .focused($inputFocused)
            .onSubmit { shell.run() }
            .onKeyPress(keys: [.init("c"), .init("d")]) { press in
              guard press.modifiers == .control else { return .ignored }
              if press.characters == "c" || press.key == .init("c") { shell.interrupt() }
              else { shell.endInput() }
              return .handled
            }
          Button { shell.run() } label: { Image(systemName: "return") }
            .help("Envoyer l’entrée").accessibilityLabel("Envoyer l’entrée")
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .padding(12)
      .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 17))
  }
}
