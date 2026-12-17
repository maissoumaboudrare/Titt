import CryptoKit
import SwiftUI

let statusEvent = Notification.Name("com.imiximik.titt.sessionStatus")
func sendAgentStatus(_ agent: String) -> Never {
  // The receiving process only displays status. A notification can never grant permission.
  let data = FileHandle.standardInput.readData(ofLength: 65537)
  if let status = agentActivity(data, agent: agent) {
    let token = SHA256.hash(data: Data(status.id.utf8)).prefix(4).map { String(format: "%02x", $0) }
      .joined()
    DistributedNotificationCenter.default().postNotificationName(
      statusEvent, object: agent, userInfo: ["session": token, "text": status.text],
      deliverImmediately: true)
  }
  print("{}")
  exit(0)
}
extension Delegate {
  @objc func sessionEvent(_ event: Notification) {
    guard let source = event.object as? String, ["Codex", "Claude"].contains(source),
      let token = event.userInfo?["session"] as? String, token.count == 8,
      token.allSatisfy({ $0.isHexDigit }),
      let label = event.userInfo?["text"] as? String,
      ["Ouvert", "En cours", "Outil en cours", "Terminé", "Fermé"].contains(label)
    else { return }
    let key = source + " · " + token
    let activity = m.activity
    if label == "Fermé" {
      activity.sessions.removeValue(forKey: key)
      return
    }
    if activity.sessions.count >= 40 && activity.sessions[key] == nil,
      let first = activity.sessions.keys.first
    {
      activity.sessions.removeValue(forKey: first)
    }
    activity.sessions[key] = label
    if label == "Terminé" { activity.post(source + " terminé", priority: 7, page: 12) }
  }
}

struct ApprovalView: View {
  let source: String
  let details: String
  let answer: (Bool?) -> Void
  @ViewState var confirm = false
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label("\(source) · Autorisation ponctuelle", systemImage: "hand.raised.fill").foregroundStyle(
        .mint
      ).bold()
      ScrollView {
        Text(details).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(
          maxWidth: .infinity, alignment: .leading)
      }
      HStack {
        Button("Dans l’outil") { answer(nil) }
        Spacer()
        Button("Refuser") { answer(false) }
        Button(confirm ? "Confirmer une fois" : "Autoriser…") {
          if confirm { answer(true) } else { confirm = true }
        }
      }
    }.padding(18).background(.black, in: RoundedRectangle(cornerRadius: 20)).preferredColorScheme(
      .dark)
  }
}
func handleHook(_ name: String) -> Never {
  func respond(_ choice: Bool?) -> Never {
    print(agentDecision(choice))
    fflush(stdout)
    exit(0)
  }
  guard ["Codex", "Claude"].contains(name), CGSessionCopyCurrentDictionary() != nil else {
    respond(nil)
  }
  let data = FileHandle.standardInput.readDataToEndOfFile()
  guard data.count <= 65536,
    let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    obj["hook_event_name"] as? String == "PermissionRequest", obj["tool_name"] is String,
    obj["tool_input"] != nil
  else { respond(nil) }
  let fields = obj.filter {
    !["session_id", "transcript_path", "hook_event_name"].contains($0.key)
  }
  guard
    let json = try? JSONSerialization.data(
      withJSONObject: fields, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
  else { respond(nil) }
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)
  guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
  else { respond(nil) }
  let rect = NSRect(
    x: screen.frame.midX - 300, y: screen.frame.maxY - max(32, screen.safeAreaInsets.top) - 332,
    width: 600, height: 330)
  let panel = Panel(
    contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  panel.isOpaque = false
  panel.backgroundColor = .clear
  panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 4)
  panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
  panel.hide = { respond(nil) }
  panel.contentView = NSHostingView(
    rootView: ApprovalView(source: name, details: String(decoding: json, as: UTF8.self)) { answer in
      respond(answer)
    })
  panel.orderFrontRegardless()
  DispatchQueue.main.asyncAfter(deadline: .now() + 45) { respond(nil) }
  app.run()
  respond(nil)
}

struct AgentSetup: View {
  @ObservedObject var activity: Activity
  @ViewState var tracking = false
  @ViewState var which = "Codex"
  @ViewState var copied = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("Agent", selection: $which) {
        Text("Codex").tag("Codex")
        Text("Claude Code").tag("Claude")
      }.pickerStyle(.segmented).onChange(of: which) { _, _ in copied = false }
      HStack {
        Text("Demander avant d’agir").bold()
        Spacer()
        Toggle("Inclure le suivi des sessions", isOn: $tracking).onChange(of: tracking) {
          copied = false
        }
      }
      Text(
        "Fusionne la configuration copiée dans "
          + (which == "Codex" ? "~/.codex/hooks.json" : "~/.claude/settings.json")
          + ", puis relance l’agent. Vérifie les autorisations dans son interface."
      ).fixedSize(horizontal: false, vertical: true)
      Text(
        "Sans réponse après 45 s, la demande revient à l’agent. Aucune autorisation automatique."
      ).foregroundStyle(.secondary)
      Button(copied ? "Configuration copiée" : "Copier la configuration") {
        let path = Bundle.main.executablePath ?? ""
        let quoted = "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let hook: [String: Any] = [
          "type": "command", "command": quoted + " --permission " + which, "timeout": 55,
        ]
        var events = ["PermissionRequest": [["hooks": [hook]]]]
        if tracking {
          let status: [String: Any] = [
            "type": "command", "command": quoted + " --status " + which, "timeout": 3,
          ]
          for name in ["SessionStart", "UserPromptSubmit", "PreToolUse", "Stop", "SessionEnd"] {
            events[name] = [["hooks": [status]]]
          }
        }
        let config = ["hooks": events]
        if let data = try? JSONSerialization.data(
          withJSONObject: config, options: [.prettyPrinted, .withoutEscapingSlashes])
        {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(String(decoding: data, as: UTF8.self), forType: .string)
          copied = true
        }
      }
      if !activity.sessions.isEmpty {
        ScrollView {
          ForEach(activity.sessions.keys.sorted(), id: \.self) { id in
            HStack {
              Text(id).monospaced()
              Spacer()
              Text(activity.sessions[id] ?? "").foregroundStyle(.mint)
            }
          }
        }
      }
    }.tile()
  }
}
