import AppKit
import WebKit

enum DeezerPage {
  private static let body = #"""
    (action, expected) => {
      if (location.protocol !== 'https:' || location.port ||
          !['www.deezer.com', 'deezer.com'].includes(location.hostname)) return null;

      if (action === 'playlists') {
        const links = new Map();
        for (const a of document.querySelectorAll('a[href*="/playlist/"]')) {
          try {
            const url = new URL(a.href);
            if (url.origin !== location.origin) continue;
            const id = url.pathname.match(/^\/(?:[a-z]{2}(?:-[a-z]{2})?\/)?playlist\/(\d{1,20})\/?$/i)?.[1];
            const name = (a.textContent?.trim() || a.title?.trim() || a.getAttribute('aria-label') || '').slice(0,120);
            if (id && name) links.set(id,{id,name});
          } catch {}
        }
        return JSON.stringify([...links.values()]);
      }
      if (/^playlist:\d{1,20}$/.test(action)) {
        location.assign('/playlist/' + action.slice(9));
        return 'ok';
      }
      const session = navigator.mediaSession;
      const metadata = session?.metadata;
      const player = document.querySelector('.player-bottom, [data-testid="player"]');
      const find = (selector, root = document) => root?.querySelector(selector);
      const str = value => typeof value === 'string' ? value.trim().slice(0, 512) : '';
      const text = selector => str(find(selector)?.textContent);
      const control = (ids, labels = []) => {
        for (const id of ids) {
          const node = find('[data-testid="' + id + '"],[data-test="' + id + '"]');
          if (node?.tagName === 'BUTTON' && !node.disabled && node.getAttribute('aria-disabled') !== 'true') return node;
        }
        for (const label of labels) {
          const node = find('button[aria-label="' + label + '" i]', player);
          if (node && !node.disabled && node.getAttribute('aria-disabled') !== 'true') return node;
        }
        return null;
      };

      const title = str(metadata?.title) || text('[data-testid="player_track_title"]') ||
        str(find('a[href*="/track/"]', player)?.textContent);
      const artist = str(metadata?.artist) || text('[data-testid="player_track_artist"]') ||
        str(find('a[href*="/artist/"]', player)?.textContent);
      const album = str(metadata?.album) || text('[data-testid="player_track_album"]') ||
        str(find('a[href*="/album/"]', player)?.textContent);
      const elements = [...document.querySelectorAll('audio')].filter(a => !!a.currentSrc && a.readyState >= 1);
      const audio = elements.find(a => !a.paused && !a.ended) ??
        elements.find(a => player?.contains(a)) ?? (elements.length === 1 ? elements[0] : null);
      const duration = Number.isFinite(audio?.duration) && audio.duration > 0 ? audio.duration : null;
      const elapsed = duration !== null && Number.isFinite(audio?.currentTime) ?
        Math.max(0, Math.min(duration, audio.currentTime)) : null;
      const volume = Number.isFinite(audio?.volume) ? audio.volume : null;
      const pause = control(['player_control_pause'], ['Pause', 'Mettre en pause']);
      const play = control(['player_control_play'], ['Play', 'Lecture']);
      const previous = control(['player_control_prev', 'player_control_previous'], ['Previous', 'Précédent', 'Titre précédent']);
      const next = control(['player_control_next'], ['Next', 'Suivant', 'Titre suivant']);
      const lyrics = control(['player_control_lyrics', 'player_lyrics_button'], ['Lyrics', 'Paroles']);
      const queue = control(['player_control_queue', 'queuelist-button'], ['Queue', 'File d’attente', "File d'attente"]);
      const addFavorite = control(['player_control_add_favorite', 'player_add_favorite'], ['Add to favorites', 'Ajouter aux favoris']);
      const removeFavorite = control(['player_control_remove_favorite', 'player_remove_favorite'], ['Remove from favorites', 'Retirer des favoris']);
      const favorite = addFavorite ?? removeFavorite;
      const key = title ? JSON.stringify([title, artist, album]) : null;
      const seekable = duration !== null && (audio?.seekable?.length ?? 0) > 0;
      const playing = audio ? !audio.paused && !audio.ended :
        session?.playbackState === 'playing' ? true :
        session?.playbackState === 'paused' ? false : pause ? true : play ? false : null;

      if (action === 'read') {
        return JSON.stringify({
          title, artist, album, tabTitle: str(document.title), key, playing, elapsed, duration,
          volume, seekable, previous: !!previous, next: !!next, toggle: !!(pause || play || audio),
          artwork: str(metadata?.artwork?.find(a => a && a.src)?.src) || str(find('img', player)?.src),
          lyric: text('[data-testid="lyrics_active_line"],[data-testid="lyrics_line"][aria-current="true"]'),
          upcoming: text('[data-testid="queue_next_track"],[data-testid="queue_current_track"] + *'),
          lyrics: !!lyrics, queue: !!queue, favorite: favorite ? !!removeFavorite : null
        });
      }
      if (!title && action !== 'lyrics' && action !== 'queue') return 'unavailable';
      if ((action === 'favorite' || action.startsWith('seek:')) && (!expected || key !== expected)) return 'changed';
      const button = {
        toggle: playing === true ? pause : playing === false ? play : (pause || play),
        previous, next, lyrics, queue, favorite
      }[action];
      if (button?.click) {
        button.click();
        return 'ok';
      }
      if (action === 'toggle' && audio) {
        if (audio.paused) audio.play()?.catch(() => {});
        else audio.pause();
        return 'ok';
      }
      if (action.startsWith('seek:') && seekable) {
        const value = Number(action.slice(5));
        if (Number.isFinite(value) && value >= 0 && value <= duration) {
          for (let i = 0; i < audio.seekable.length; i++) {
            if (value >= audio.seekable.start(i) && value <= audio.seekable.end(i)) {
              audio.currentTime = value;
              return 'ok';
            }
          }
        }
      }
      if (action.startsWith('volume:') && audio) {
        const value = Number(action.slice(7));
        if (Number.isFinite(value) && value >= 0 && value <= 1) {
          audio.volume = value;
          return 'ok';
        }
      }
      return 'unavailable';
    }
    """#

  static func script(_ action: String = "read", expected: String? = nil) -> String {
    // JSON quoting keeps metadata and command values as arguments rather than source code.
    let values = [action, expected].map { $0 as Any? ?? NSNull() }
    let encoded = try? JSONSerialization.data(withJSONObject: values)
    return "(\(body))(...\(encoded.map { String(decoding: $0, as: UTF8.self) } ?? "[]"))"
  }

  static func allowed(_ url: URL) -> Bool {
    guard url.scheme == "https", url.port == nil, url.user == nil, url.password == nil,
      let host = url.host?.lowercased()
    else { return false }
    return host == "deezer.com" || host.hasSuffix(".deezer.com")
  }
}

final class DeezerWindow: NSObject, WKNavigationDelegate {
  private var window: NSWindow?
  private var web: WKWebView?
  var isOpen: Bool { web != nil }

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
    win.title = "Deezer dans Titt"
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

  func openPlaylist(_ url: URL) {
    guard DeezerPage.allowed(url) else { return }
    open()
    web?.load(URLRequest(url: url))
  }
  func stop() {
    web?.pauseAllMediaPlayback()
    web?.stopLoading()
    window?.close()
    web = nil
    window = nil
  }

  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard action.targetFrame?.isMainFrame != false else {
      decisionHandler(.allow)
      return
    }
    guard let url = action.request.url, DeezerPage.allowed(url) else {
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }

  func evaluate(_ script: String, completion: @escaping (String?) -> Void) {
    guard let web else {
      completion(nil)
      return
    }
    web.evaluateJavaScript(script) { [weak self, weak web] value, _ in
      guard let web, self?.web === web else {
        completion(nil)
        return
      }
      completion(value as? String)
    }
  }
}
