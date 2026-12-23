import SwiftUI

struct WidgetComposer: View {
  let layout: WidgetLayout
  @Binding var split: Double
  let save: (WidgetLayout) -> Void
  let done: () -> Void
  @ViewState private var token = UUID().uuidString
  @ViewState private var targeted: Int?
  var body: some View {
    VStack(spacing: 7) {
      HStack(spacing: 7) {
        ForEach(layout.columns.indices, id: \.self) { slot in
          VStack(spacing: 6) {
            HStack {
              Image(systemName: "line.3.horizontal").frame(width: 32, height: 20)
                .contentShape(Rectangle()).draggable(token + "-" + String(slot)).help(
                  "Glisser vers une autre colonne")
              Spacer()
              if layout.columns[slot] != 0 {
                icon("minus.circle", "Enlever le widget") { assign(0, at: slot) }
              }
            }
            Picker(
              "Widget \(slot+1)",
              selection: Binding(get: { layout.columns[slot] }, set: { assign($0, at: slot) })
            ) {
              ForEach(widgetNames.indices, id: \.self) { i in Text(widgetNames[i]).tag(i) }
            }.labelsHidden().frame(maxWidth: .infinity).controlSize(.small)
            if layout.visible.count > 1 && layout.columns[slot] != 0 {
              Slider(value: size(slot), in: layout.visible.count == 2 ? 0.38...0.62 : 0.65...1.45)
                .controlSize(.small).accessibilityLabel("Largeur relative")
            } else {
              Color.clear.frame(height: 15)
            }
          }.padding(.horizontal, 10).padding(.vertical, 6).frame(maxWidth: .infinity)
            .background(
              targeted == slot ? Color.mint.opacity(0.22) : .white.opacity(0.085),
              in: RoundedRectangle(cornerRadius: 14)
            )
            .dropDestination(for: String.self) { items, _ in
              guard let value = items.first,
                let from = layout.columns.indices.first(where: { value == token + "-" + String($0) }
                )
              else { return false }
              var next = layout
              next.move(from: from, to: slot)
              if layout.visible.count == 2
                && next.visible.map({ next.columns[$0] })
                  != layout.visible.map({ layout.columns[$0] })
              {
                split = 1 - split
              }
              save(next)
              return true
            } isTargeted: { hit in
              if hit { targeted = slot } else if targeted == slot { targeted = nil }
            }
        }
      }
      HStack {
        Text("Glisse les poignées pour réorganiser les colonnes.").font(.caption).foregroundStyle(
          .secondary)
        Spacer()
        Button("Terminer", action: done).controlSize(.small)
      }
    }
  }
  func assign(_ value: Int, at index: Int) {
    var next = layout
    next.columns[index] = value
    next.sizes[index] = 1
    save(next)
  }
  func size(_ index: Int) -> Binding<Double> {
    Binding(
      get: {
        if layout.visible.count == 2 { return layout.visible.first == index ? split : 1 - split }
        return layout.sizes[index]
      },
      set: { value in
        if layout.visible.count == 2 {
          split = layout.visible.first == index ? value : 1 - value
        } else {
          var next = layout
          next.sizes[index] = value
          save(next)
        }
      })
  }
}
