import AppKit
import WebKit

// No request, cookie store, account, or installed browser is involved.
let app = NSApplication.shared
let configuration = WKWebViewConfiguration()
configuration.websiteDataStore = .nonPersistent()
let signals = PlayerSignals()
var received = 0
signals.changed = { received += 1 }
signals.install(in: configuration)
let view = WKWebView(frame: .zero, configuration: configuration)
let html = """
  <!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'">
  <title>Exemple</title>
  <div class="player-bottom">
    <a href="/track/1">Vagues</a><a href="/artist/4">Quartet</a>
    <a href="/album/6">Marées</a>
    <span class="slider-counter-current">1:02</span><span class="slider-counter-max">4:10</span>
    <input data-testid="player_progress" type="range" min="0" max="1000" value="248">
    <input data-testid="player_volume" type="range" min="0" max="100" value="65">
    <button aria-label="Pause"></button><button aria-label="Aléatoire" aria-pressed="true"></button>
    <button aria-label="Répéter" aria-pressed="false"></button>
  </div>
  <nav><a href="/fr/profile/345/playlists">Bibliothèque</a></nav>
  <button data-testid="playlist_play_button"></button>
  <div><p>Un</p><p data-testid="lyrics_active_line">Deux</p><p>Trois</p></div>
  <div data-testid="queue_list">
    <div data-testid="queue_track" aria-current="true">Vagues</div>
    <div data-testid="queue_track"><a href="/track/57">Pluie</a><a href="/artist/8">Duo</a><button aria-label="Lecture"></button></div>
    <div data-testid="queue_item"><a href="/track/73">Soleil</a></div>
  </div>
  """
var count = 0
func check(_ value: Bool, _ label: String) {
  guard value else {
    print("Échec WebKit ·", label)
    exit(1)
  }
  count += 1
}
func evalJS(_ code: String) async throws -> String {
  let result = try await view.evaluateJavaScript(code)
  return result as? String ?? ""
}
func test() async throws {
  _ = try await evalJS(
    """
    window.counts = {input:0,change:0,click:0};
    for (const type of Object.keys(counts)) document.addEventListener(type, ev=>{ev.preventDefault();counts[type]++});
    'ok'
    """)
  let json = try await evalJS(DeezerPage.script())
  let info = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
  let key = info["key"] as? String
  check(info["title"] as? String == "Vagues", "titre")
  check(info["artist"] as? String == "Quartet", "artiste")
  check(info["album"] as? String == "Marées", "album")
  check(info["duration"] as? Double == 250, "durée")
  check(info["elapsed"] as? Double == 62, "écoulé")
  check(info["seekable"] as? Bool == true, "curseur")
  check(info["volume"] as? Double == 0.65, "volume")
  check(info["shuffled"] as? Bool == true, "aléatoire")
  check(info["repeating"] as? Bool == false, "répétition")
  check(
    info["previousLine"] as? String == "Un" && info["lyric"] as? String == "Deux"
      && info["nextLine"] as? String == "Trois", "paroles")
  let entries = info["entries"] as! [[String: Any]]
  check(
    entries.count == 2 && entries.first?["token"] as? String == "1:57"
      && entries.last?["token"] is NSNull, "file")
  for (action, result) in [
    ("probe", "active"), ("library", "ok"), ("start:77", "changed"), ("start:909", "ok"),
    ("seek:125", "ok"), ("volume:0.41", "ok"), ("repeat", "ok"), ("shuffle", "ok"),
    ("entry:1:57", "ok"), ("entry:1:73", "changed"), ("entry:2:73", "changed"),
  ] {
    check(try await evalJS(DeezerPage.script(action, expected: key)) == result, action)
  }
  check(
    try await evalJS("JSON.stringify(counts)") == #"{"input":2,"change":2,"click":5}"#, "événements"
  )
  check(
    try await evalJS("[...document.querySelectorAll('input')].map(e=>e.value).join(',')")
      == "500,41", "valeurs")
  _ = try await evalJS("document.querySelector('a').textContent='Autre';'ok'")
  check(
    try await evalJS(DeezerPage.script("toggle", expected: key)) == "changed", "changement de piste"
  )
  try await Task.sleep(nanoseconds: 400_000_000)
  let initial = received
  check(initial > 0, "signal initial")
  check(
    try await evalJS("typeof window.webkit?.messageHandlers?.playerChanged") == "undefined",
    "isolation du script")
  _ = try await evalJS(
    "for(let i=0;i<20;i++)document.querySelector('[data-testid=lyrics_active_line]').textContent=String(i);'ok'"
  )
  try await Task.sleep(nanoseconds: 400_000_000)
  check(received == initial + 1, "regroupement des changements de paroles")
  _ = try await evalJS(
    "const a = document.createElement('audio');document.body.appendChild(a);a.dispatchEvent(new Event('pause'));'ok'"
  )
  try await Task.sleep(nanoseconds: 400_000_000)
  check(received == initial + 2, "événement audio")
  print(count, "contrôles WebKit sur page locale OK")
}
final class Delegate: NSObject, WKNavigationDelegate {
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    Task { @MainActor in
      do {
        try await test()
        exit(0)
      } catch {
        print(error)
        exit(1)
      }
    }
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    decisionHandler(action.navigationType == .other ? .allow : .cancel)
  }
}
let delegate = Delegate()
view.navigationDelegate = delegate
view.loadHTMLString(html, baseURL: URL(string: "https://www.deezer.com/fr/playlist/909")!)
DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
  print("Délai WebKit dépassé")
  exit(2)
}
app.run()
