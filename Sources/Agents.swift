import SwiftUI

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
  @ViewState var which = "Codex"
  @ViewState var copied = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("Agent", selection: $which) {
        Text("Codex").tag("Codex")
        Text("Claude Code").tag("Claude")
      }.pickerStyle(.segmented).onChange(of: which) { _, _ in copied = false }
      Text("Demander avant d’agir").bold()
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
        let config = ["hooks": ["PermissionRequest": [["hooks": [hook]]]]]
        if let data = try? JSONSerialization.data(
          withJSONObject: config, options: [.prettyPrinted, .withoutEscapingSlashes])
        {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(String(decoding: data, as: UTF8.self), forType: .string)
          copied = true
        }
      }
    }.tile()
  }
}
