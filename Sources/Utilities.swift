import IOBluetooth
import SQLite3
import SwiftUI
import UniformTypeIdentifiers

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
