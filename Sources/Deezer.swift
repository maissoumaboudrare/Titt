import SwiftUI
import WebKit

// Only inspect the main Deezer document after an explicit launch.
final class DeezerWindow: NSObject, WKNavigationDelegate {
  var window: NSWindow?
  var web: WKWebView?
  var waiting = false
  func open() {
    if let window {
      window.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
      return
    }
    let config = WKWebViewConfiguration()
    config.mediaTypesRequiringUserActionForPlayback = []
    let view = WKWebView(frame: .zero, configuration: config)
    let win = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 1100, height: 720),
      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
    )
    win.title = "Deezer · Titt — fermer masque le lecteur"
    win.isReleasedWhenClosed = false
    win.contentView = view
    win.center()
    win.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    window = win
    web = view
    view.navigationDelegate = self
    view.load(URLRequest(url: URL(string: "https://www.deezer.com/")!))
  }
  func stop() {
    web?.pauseAllMediaPlayback()
    web?.stopLoading()
    window?.close()
    web = nil
    window = nil
    waiting = false
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard action.targetFrame?.isMainFrame != false else {
      decisionHandler(.allow)
      return
    }
    guard let url = action.request.url, url.scheme == "https", let h = url.host else {
      decisionHandler(.cancel)
      return
    }
    if h == "deezer.com" || h.hasSuffix(".deezer.com") {
      decisionHandler(.allow)
    } else {
      decisionHandler(.cancel)
      if action.navigationType == .linkActivated { NSWorkspace.shared.open(url) }
    }
  }
  static let inspect = #"""
    (()=>{
    if(!['www.deezer.com','deezer.com'].includes(location.hostname))return null;
    const q=s=>document.querySelector(s),text=s=>q(s)?.textContent?.trim()||'';
    const m=navigator.mediaSession?.metadata,p=q('.player-bottom, [data-testid="player"],footer'),a=q('audio,video');
    const title=m?.title||text('[data-testid="player_track_title"]')||p?.querySelector('a[href*="/track/"]')?.textContent?.trim()||document.title;
    const artist=m?.artist||text('[data-testid="player_track_artist"]')||p?.querySelector('a[href*="/artist/"]')?.textContent?.trim()||'';
    const art=m?.artwork?.[0]?.src||p?.querySelector('img')?.src||'';
    const lyric=text('[data-testid="lyrics_active_line"],[data-testid="lyrics_line"][aria-current="true"],[class*="lyrics"] [aria-current="true"]');
    const next=text('[data-testid="queue_next_track"],[data-testid="queue_current_track"] + *');
    return {title,artist,art,lyric,next,elapsed:a?.currentTime||0,duration:Number.isFinite(a?.duration)?a.duration:0,volume:a?.volume??-1};
    })()
    """#
  func inspect(_ media: Media) {
    guard let web, !waiting else { return }
    waiting = true
    web.evaluateJavaScript(Self.inspect) { [weak self, weak media, weak web] result, _ in
      guard let self, let media, let web, self.web === web else { return }
      self.waiting = false
      guard !media.adjusting, media.source == .integrated, media.enabled else { return }
      guard let data = result as? [String: Any] else {
        media.clear()
        media.hint = "Ouvre Deezer ou choisis Chrome"
        return
      }
      let title = cleanTitle(data["title"] as? String ?? "")
      let artist = data["artist"] as? String ?? ""
      media.track = [title, artist].filter { !$0.isEmpty }.joined(separator: " · ")
      media.art = URL(string: data["art"] as? String ?? "").flatMap { u in
        u.scheme == "https"
          && (u.host?.hasSuffix(".dzcdn.net") == true || u.host?.hasSuffix(".deezer.com") == true)
          ? u : nil
      }
      media.lyric = data["lyric"] as? String ?? ""
      media.next = data["next"] as? String ?? ""
      media.elapsed = data["elapsed"] as? Double ?? 0
      media.duration = data["duration"] as? Double ?? 0
      media.volume = data["volume"] as? Double ?? -1
      media.hint = "Lance un morceau dans Deezer"
    }
  }
  func command(_ action: String) {
    guard let web else {
      open()
      return
    }
    let js = #"""
      (()=>{
      if(!['www.deezer.com','deezer.com'].includes(location.hostname))return false;
      const a=document.querySelector('audio,video'),cmd='\#(action)';
      if(cmd.startsWith('volume:') && a){a.volume=Number(cmd.slice(7));return true}
      if(cmd.startsWith('seek:') && a){a.currentTime=Number(cmd.slice(5));return true}
      const names=cmd==='toggle'?['pause','play']:cmd==='back'?['prev','previous']:cmd==='lyrics'?['lyrics']:['next'];
      for(const n of names){
      const b=document.querySelector('[data-testid="player_control_'+n+'"],[data-test="player_control_'+n+'"],button[aria-label="'+n+'" i]');
      if(b){b.click();return true}
      }
      if(cmd==='toggle'&&a){if(a.paused)a.play();else a.pause();return true}
      return false
      })()
      """#
    web.evaluateJavaScript(js) { [weak self] value, _ in if value as? Bool != true { self?.open() }
    }
  }
}
