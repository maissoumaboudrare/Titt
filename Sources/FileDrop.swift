import SwiftUI
import UniformTypeIdentifiers

struct FileDestinations: View {
  let selected: FileTarget
  let temporary: Bool
  @Environment(\.accessibilityReduceMotion) var reduced
  var body: some View {
    HStack(spacing: 10) {
      ForEach(FileTarget.allCases, id: \.self) { item in
        let active = selected == item
        VStack(spacing: 10) {
          Image(
            systemName: ["tray.and.arrow.down", "airplayaudio", "arrow.triangle.2.circlepath"][
              item.rawValue]
          )
          .font(.system(size: 30, weight: .medium))
          .scaleEffect(active && !reduced ? 1.14 : 1)
          Text([temporary ? "Session" : "Poche", "AirDrop", "Convertir"][item.rawValue]).font(
            .headline)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
          .foregroundStyle(active ? .white : .white.opacity(0.66))
          .background(
            active ? Color.blue.opacity(0.76) : .white.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 20)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 20).strokeBorder(
              active ? .white.opacity(0.5) : .clear, lineWidth: 1))
      }
    }.padding(.vertical, 8)
  }
}

struct NotchFileDrop: DropDelegate {
  let m: Model
  @Binding var target: FileTarget?
  @Binding var returnPage: Int?
  @Binding var tab: Int
  func dropEntered(info: DropInfo) {
    if target == nil {
      if m.expanded { returnPage = m.page }
      target = .pocket
      m.page = 3
      m.show(true)
    }
  }
  func dropUpdated(info: DropInfo) -> DropProposal? {
    let point = info.location
    let value = FileTarget.at(
      x: point.x, y: point.y, width: m.panelSize.width, top: m.top, height: m.panelSize.height)
    if value != target { target = value }
    return DropProposal(operation: .copy)
  }
  func dropExited(info: DropInfo) {
    guard target != nil else { return }
    target = nil
    if let page = returnPage { m.page = page } else if !m.pinned { m.show(false) }
    returnPage = nil
  }
  func performDrop(info: DropInfo) -> Bool {
    let providers = info.itemProviders(for: [UTType.fileURL])
    guard !providers.isEmpty else {
      dropExited(info: info)
      return false
    }
    let destination = target ?? .pocket
    target = nil
    returnPage = nil
    m.page = 3
    m.show(true)
    m.pinned = true
    m.dropMessage = ""
    let temporary = tab == 1
    if destination == .pocket && !temporary { tab = 0 }
    let group = DispatchGroup()
    var files = [URL?](repeating: nil, count: providers.count)
    for (index, provider) in providers.enumerated() {
      group.enter()
      provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
        let url = data.flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
        DispatchQueue.main.async {
          if let url, url.isFileURL { files[index] = url }
          group.leave()
        }
      }
    }
    group.notify(queue: .main) {
      let urls = files.compactMap { $0 }
      if urls.count != providers.count { m.dropMessage = "Certaines références sont illisibles." }
      guard !urls.isEmpty else { return }
      switch destination {
      case .pocket: for url in urls.reversed() { m.add(url, temporary: temporary) }
      case .convert: m.conversion = urls
      case .airDrop:
        guard let service = NSSharingService(named: .sendViaAirDrop),
          service.canPerform(withItems: urls)
        else {
          m.dropMessage = "AirDrop indisponible pour ces fichiers."
          return
        }
        service.perform(withItems: urls)
      }
    }
    return true
  }
}
