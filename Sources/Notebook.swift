import SwiftUI

struct NotesWindow: View {
  @ObservedObject var model: Model
  @ViewState var preview = false
  @ViewState var removing = false
  @ViewState var search = ""
  var body: some View {
    HStack {
      VStack {
        HStack {
          Text("Mes notes").bold()
          Spacer()
          icon("plus", "Créer une note") {
            model.book.add()
            preview = false
            search = ""
          }
        }
        TextField("Rechercher", text: $search)
        ScrollView {
          ForEach(
            model.book.notes.filter {
              search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
                || $0.text.localizedCaseInsensitiveContains(search)
            }
          ) { note in
            Button {
              model.book.selected = note.id
            } label: {
              Text(note.title.isEmpty ? "Sans titre" : note.title).lineLimit(1).frame(
                maxWidth: .infinity, alignment: .leading
              ).padding(8).background(
                model.book.selected == note.id ? Color.accentColor.opacity(0.25) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain)
          }
        }
      }.frame(width: 172)
      Divider()
      VStack {
        HStack {
          TextField(
            "Titre",
            text: Binding(
              get: { model.book.notes[model.book.index].title },
              set: { model.book.notes[model.book.index].title = $0 })
          ).font(.headline).textFieldStyle(.plain)
          Button(preview ? "Modifier" : "Aperçu") { preview.toggle() }
          icon("trash", "Supprimer") { removing = true }.disabled(model.book.notes.count == 1)
            .confirmationDialog("Supprimer cette note ?", isPresented: $removing) {
              Button("Supprimer", role: .destructive) { model.book.remove() }
            }
        }
        Divider()
        if preview {
          ScrollView {
            Text(
              (try? AttributedString(
                markdown: model.note,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                ?? AttributedString(model.note)
            ).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
          }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          TextEditor(text: $model.note).id(model.book.selected).font(.body)
        }
        Text("Markdown local · **gras**   *italique*   \u{60}code\u{60}").font(.caption)
          .foregroundStyle(.secondary)
      }.padding(8)
    }.padding(16).frame(minWidth: 520, minHeight: 320)
  }
}
