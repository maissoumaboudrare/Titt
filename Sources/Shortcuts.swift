import SwiftUI

struct LocalShortcuts: View {
  @AppStorage("localShortcuts") var names = ""
  @ViewState var draft = ""
  var shortcuts: [String] { names.components(separatedBy: "\n").filter { !$0.isEmpty } }
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        TextField("Nom dans Raccourcis", text: $draft).onSubmit { add() }
        icon("plus", "Ajouter le raccourci") { add() }
      }
      ScrollView {
        ForEach(shortcuts, id: \.self) { name in
          HStack {
            Button {
              var c = URLComponents()
              c.scheme = "shortcuts"
              c.host = "run-shortcut"
              c.queryItems = [URLQueryItem(name: "name", value: name)]
              if let url = c.url { NSWorkspace.shared.open(url) }
            } label: {
              Label(name, systemImage: "play.circle").lineLimit(1)
            }.buttonStyle(.plain)
            Spacer()
            icon("xmark", "Retirer") {
              names = shortcuts.filter { $0 != name }.joined(separator: "\n")
            }
          }
        }
      }
      Button("Ouvrir Raccourcis") { NSWorkspace.shared.open(URL(string: "shortcuts://")!) }
    }.tile()
  }
  private func add() {
    let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !clean.isEmpty, !clean.contains("\n"), !shortcuts.contains(clean) else { return }
    names = (shortcuts + [clean]).joined(separator: "\n")
    draft = ""
  }
}
