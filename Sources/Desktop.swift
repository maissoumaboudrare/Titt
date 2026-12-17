import AppKit

// The scan only descends into containers of Deezer's main window. Text is
// fetched only inside a named player. An unrecognised layout has no controls.
struct DesktopPlayer {
  let playback: Playback
  let buttons: [TransportButton: AXUIElement]
  static func read(pid: pid_t, title: String) -> Self? {
    guard AXIsProcessTrusted(),
      NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == Player.desktop.id
    else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.12)
    var value: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(app, kAXMainWindowAttribute as CFString, &value) == .success,
      let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    let deadline = ProcessInfo.processInfo.systemUptime + 0.45
    var stack: [(AXUIElement, Int, Bool)] = [(value as! AXUIElement, 0, false)]
    var visited = 0
    var metadata = DesktopMetadata()
    var candidates = [TransportButton: [AXUIElement]]()
    var found = false
    while let (element, depth, inside) = stack.popLast() {
      guard visited < 300, ProcessInfo.processInfo.systemUptime < deadline else { break }
      visited += 1
      AXUIElementSetMessagingTimeout(element, 0.08)
      var attrs: CFArray?
      let names = [
        "AXRole", "AXIdentifier", "AXDOMIdentifier", "AXDOMClassList", "AXRoleDescription",
      ]
      guard
        AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &attrs) == .success,
        let data = attrs as? [Any], data.count == names.count, let role = data[0] as? String
      else { continue }
      let tags =
        [data[1] as? String, data[2] as? String, data[4] as? String].compactMap { $0?.lowercased() }
        + (data[3] as? [String] ?? [])
      let isContainer = [
        "AXWindow", "AXGroup", "AXWebArea", "AXScrollArea", "AXSplitGroup", "AXToolbar",
        "AXGenericElement", "AXLandmarkRegion",
      ].contains(role)
      let player =
        inside
        || (isContainer
          && tags.contains(where: {
            [
              "player-bottom", "player", "music player", "lecteur audio", "barre de lecture",
              "player-controls", "player-track",
            ].contains($0)
          }))
      if player && ["AXButton", "AXLink", "AXStaticText", "AXImage"].contains(role) {
        found = true
        var info: CFArray?
        guard
          AXUIElementCopyMultipleAttributeValues(
            element, ["AXTitle", "AXDescription", "AXValue", "AXURL", "AXEnabled"] as CFArray, [],
            &info) == .success, let values = info as? [Any], values.count == 5
        else { continue }
        let labels = values.prefix(3).compactMap { $0 as? String }.filter { !$0.isEmpty }
        if role == "AXButton" {
          guard values[4] as? Bool != false,
            let action = (tags + labels).compactMap({ TransportButton($0) }).first
          else { continue }
          candidates[action, default: []].append(element)
        } else if let name = labels.first {
          let url = values[3] as? URL ?? (values[3] as? String).flatMap(URL.init(string:))
          for tag in tags + [""] {
            metadata.add(name, tag: tag, link: role == "AXLink" ? url : nil)
          }
        }
      }
      if isContainer && depth < 16 {
        var children: CFArray?
        if AXUIElementCopyAttributeValues(
          element, kAXChildrenAttribute as CFString, 0, 48, &children) == .success,
          let list = children as? [AXUIElement]
        {
          // The web player normally sits below the page, after the library.
          for child in list { stack.append((child, depth + 1, player)) }
        }
      }
    }
    guard found else { return nil }
    let buttons = candidates.compactMapValues { $0.count == 1 ? $0.first : nil }
    let playing: Bool? =
      (buttons[.play] != nil) == (buttons[.pause] != nil) ? nil : buttons[.pause] != nil
    var snapshot = Playback(
      title: metadata.title, artist: metadata.artist, album: metadata.album, tabTitle: title,
      key: metadata.id, playing: playing, elapsed: metadata.elapsed, duration: metadata.duration,
      previous: buttons[.previous] != nil, next: buttons[.next] != nil, toggle: playing != nil,
      shuffle: buttons[.shuffle] != nil, repeatAvailable: buttons[.repeatMode] != nil)
    snapshot.sanitize()
    guard snapshot.toggle || !snapshot.title.isEmpty || snapshot.next || snapshot.previous else {
      return nil
    }
    return Self(playback: snapshot, buttons: buttons)
  }
  func press(_ action: PlaybackAction, expected: Playback) -> String {
    guard expected.key == playback.key, expected.title == playback.title,
      expected.artist == playback.artist
    else { return "changed" }
    let button: TransportButton
    switch action {
    case .toggle:
      guard let playing = playback.playing, expected.playing == playing else { return "changed" }
      button = playing ? .pause : .play
    case .next: button = .next
    case .previous: button = .previous
    case .shuffle: button = .shuffle
    case .repeatMode: button = .repeatMode
    default: return "unavailable"
    }
    guard let element = buttons[button],
      AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    else { return "unavailable" }
    return "ok"
  }
}
