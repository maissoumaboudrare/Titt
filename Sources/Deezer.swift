import AppKit
import WebKit

enum DeezerPage {
  private static let body = #"""
    (action, expected) => {
      if (location.protocol !== 'https:' || location.port || location.username || location.password ||
          !['www.deezer.com', 'deezer.com'].includes(location.hostname)) return null;

      if (action === 'playlists') {
        const links = new Map();
        for (const a of document.querySelectorAll('a[href*="/playlist/"]')) {
          try {
            const url = new URL(a.href);
            if (url.origin !== location.origin || url.username || url.password) continue;
            const id = url.pathname.match(/^\/(?:[a-z]{2}(?:-[a-z]{2})?\/)?playlist\/(\d{1,20})\/?$/i)?.[1];
            const name = (a.textContent?.trim() || a.title?.trim() || a.getAttribute('aria-label') || '').slice(0,120);
            if (id && name) links.set(id,{id,name});
          } catch {}
        }
        return JSON.stringify([...links.values()]);
      }
      if (/^playlist:\d{1,20}$/.test(action)) {
        const target = action.slice(9);
        const link = [...document.querySelectorAll('a[href*="/playlist/"]')].find(a => {
          try {
            const u = new URL(a.href);
            return u.origin === location.origin && !u.username && !u.password &&
              u.pathname.match(/^\/(?:[a-z]{2}(?:-[a-z]{2})?\/)?playlist\/(\d{1,20})\/?$/i)?.[1] === target &&
              a.target !== '_blank' && typeof a.click === 'function';
          } catch { return false; }
        });
        if (link) link.click();
        else location.assign('/playlist/' + target);
        return 'ok';
      }
      if (action === 'library') {
        const profile = [...document.querySelectorAll('a[href*="/profile/"]')].find(a => {
          try {
            const u = new URL(a.href);
            return u.origin === location.origin && !u.username && !u.password &&
              /^\/(?:[a-z]{2}(?:-[a-z]{2})?\/)?profile\/\d{1,20}\/playlists\/?$/i.test(u.pathname) &&
              a.closest('nav,aside,[data-testid="sidebar"]') && a.target !== '_blank';
          } catch { return false; }
        });
        if (!profile) return 'unavailable';
        profile.click();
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
      const pagePlaylist = location.pathname?.match(/^\/(?:[a-z]{2}(?:-[a-z]{2})?\/)?playlist\/(\d{1,20})\/?$/i)?.[1] ?? null;
      const startList = pagePlaylist ? control(['playlist_play_button', 'playlist_play', 'playlist_header_play']) ??
        find('button[aria-label="Lecture" i]:enabled,button[aria-label="Play" i]:enabled',
          find('[data-testid="playlist_header"],.page-playlist .heading')) : null;
      if (action.startsWith('start:')) {
        if (!pagePlaylist || action.slice(6) !== pagePlaylist) return 'changed';
        if (!startList || startList.getAttribute('aria-disabled') === 'true') return 'unavailable';
        startList.click();
        return 'ok';
      }
      const elements = [...document.querySelectorAll('audio')].filter(a => !!a.currentSrc && a.readyState >= 1);
      const audio = elements.find(a => !a.paused && !a.ended) ??
        elements.find(a => player?.contains(a)) ?? (elements.length === 1 ? elements[0] : null);
      const seconds = value => {
        if (!/^(?:\d{1,3}:)?\d{1,2}:[0-5]\d$/.test(value)) return null;
        const parts = value.split(':').map(Number);
        if (parts.length === 3 && parts[1] > 59) return null;
        return parts.reduce((sum,n) => sum * 60 + n, 0);
      };
      const label = selector => str(find(selector,player)?.textContent);
      const total = seconds(label('[data-testid="player_duration"],.slider-counter-max,.player-duration'));
      const time = seconds(label('[data-testid="player_elapsed"],.slider-counter-current,.player-elapsed'));
      const duration = Number.isFinite(audio?.duration) && audio.duration > 0 ? audio.duration :
        (total > 0 ? total : null);
      const progress = find('[data-testid="player_progress"] input[type="range"],input[type="range"][data-testid="player_progress"],.player-progress input[type="range"]',player);
      const level = find('[data-testid="player_volume"] input[type="range"],input[type="range"][data-testid="player_volume"],.player-volume input[type="range"]',player);
      const fraction = el => {
        if (!el || el.disabled || el.getAttribute('aria-disabled') === 'true' || el.min && Number(el.min) !== 0 ||
            !el.max || !(Number(el.max)>0) || !Number.isFinite(Number(el.max))) return null;
        const f = el.valueAsNumber / Number(el.max);
        return f >= 0 && f <= 1 ? f : null;
      };
      const progressValue = fraction(progress);
      const rangeSet = (el,f) => {
        const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value')?.set;
        if (!set || fraction(el) === null) return 'unavailable';
        set.call(el,String(f * Number(el.max)));
        for (const type of ['input','change']) el.dispatchEvent(new Event(type,{bubbles:true}));
        return 'ok';
      };
      const elapsed = duration === null ? null : Number.isFinite(audio?.currentTime) ?
        Math.max(0, Math.min(duration, audio.currentTime)) : time !== null && time <= duration ?
        time : progressValue !== null ? duration * progressValue : null;
      const volume = Number.isFinite(audio?.volume) ? audio.volume : fraction(level);
      const pause = control(['player_control_pause'], ['Pause', 'Mettre en pause']);
      const play = control(['player_control_play'], ['Play', 'Lecture']);
      const previous = control(['player_control_prev', 'player_control_previous'], ['Previous', 'Précédent', 'Titre précédent']);
      const next = control(['player_control_next'], ['Next', 'Suivant', 'Titre suivant']);
      const lyrics = control(['player_control_lyrics', 'player_lyrics_button'], ['Lyrics', 'Paroles']);
      const queue = control(['player_control_queue', 'queuelist-button'], ['Queue', 'File d’attente', "File d'attente"]);
      const addFavorite = control(['player_control_add_favorite', 'player_add_favorite'], ['Add to favorites', 'Ajouter aux favoris']);
      const removeFavorite = control(['player_control_remove_favorite', 'player_remove_favorite'], ['Remove from favorites', 'Retirer des favoris']);
      const favorite = addFavorite ?? removeFavorite;
      const shuffle = control(['player_control_shuffle','shuffle_button'],['Shuffle','Lecture aléatoire','Aléatoire']);
      const repeat = control(['player_control_repeat','repeat_button'],['Repeat','Répéter','Répétition']);
      const pressed = button => ({true:true,false:false})[button?.getAttribute('aria-pressed')] ?? null;
      const line = find('[data-testid="lyrics_active_line"],[data-testid="lyrics_line"][aria-current="true"],.lyrics-line[aria-current="true"]');
      const queueView = find('[data-testid="queue_list"],[data-testid="queuelist"],.queuelist');
      const rows = [...(queueView?.querySelectorAll('[data-testid="queue_track"],[data-testid="queue_item"],.queuelist-item') ?? [])];
      const current = rows.findIndex(row => row.getAttribute('aria-current') === 'true' || row.classList.contains('is-active'));
      const queueEntries = () => rows.slice(current+1,current+25).map((row,offset) => {
        const link = find('a[href*="/track/"]',row);
        const name = str(link?.textContent || find('[data-testid="track_title"],.track-title',row)?.textContent).slice(0,150);
        const artist = str(find('a[href*="/artist/"]',row)?.textContent).slice(0,100);
        const id = link?.pathname?.match(/\/track\/(\d{1,20})\/?$/)?.[1];
        const start = find('button[data-testid="track_play"]:enabled,button[aria-label="Lecture" i]:enabled,button[aria-label="Play" i]:enabled',row);
        const token = id && start && start.getAttribute('aria-disabled') !== 'true' ? (current+1+offset)+':'+id : null;
        return {name,artist,token,start};
      }).filter(entry => entry.name);
      const trackID = find('a[href*="/track/"]', player)?.pathname?.match(/\/track\/(\d{1,20})\/?$/)?.[1];
      const key = title ? JSON.stringify([title, artist, album, trackID ?? null]) : null;
      const seekable = !!key && elapsed !== null && (audio ? (audio.seekable?.length ?? 0) > 0 : progressValue !== null);
      const playing = audio ? !audio.paused && !audio.ended :
        session?.playbackState === 'playing' ? true :
        session?.playbackState === 'paused' ? false : pause ? true : play ? false : null;

      if (action === 'probe') return playing === true ? 'active' : playing === false ? (expected && key === expected ? 'pausedMatch' : 'inactive') : 'unknown';
      if (action === 'read') {
        return JSON.stringify({
          title, artist, album, tabTitle: str(document.title), key, playing, elapsed, duration,
          volume, seekable, previous: !!previous, next: !!next, toggle: !!(pause || play || audio),
          artwork: str(metadata?.artwork?.find(a => a && a.src)?.src) || str(find('img', player)?.src),
          lyric: str(line?.textContent), previousLine: str(line?.previousElementSibling?.textContent),
          nextLine: str(line?.nextElementSibling?.textContent), entries: queueEntries().map(({name,artist,token}) => ({name,artist,token})),
          shuffle: !!shuffle, shuffled: pressed(shuffle), repeatAvailable: !!repeat, repeating: pressed(repeat),
          playablePlaylist: startList ? pagePlaylist : null,
          upcoming: text('[data-testid="queue_next_track"],[data-testid="queue_current_track"] + *'),
          lyrics: !!lyrics, queue: !!queue, favorite: favorite ? !!removeFavorite : null
        });
      }
      if (!title && !['lyrics','queue','toggle','next','previous'].includes(action)) return 'unavailable';
      if (expected && key !== expected) return 'changed';
      if (!expected && (action === 'favorite' || action.startsWith('seek:') || action.startsWith('entry:'))) return 'changed';
      if (action.startsWith('entry:')) {
        const entry = queueEntries().find(item => item.token && item.token === action.slice(6));
        if (!entry) return 'changed';
        entry.start.click();
        return 'ok';
      }
      const button = {
        toggle: playing === true ? pause : playing === false ? play : (pause || play),
        previous, next, lyrics, queue, favorite, shuffle, repeat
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
          if (!audio) return rangeSet(progress,value/duration);
          for (let i = 0; i < audio.seekable.length; i++) {
            if (value >= audio.seekable.start(i) && value <= audio.seekable.end(i)) {
              audio.currentTime = value;
              return 'ok';
            }
          }
        }
      }
      if (action.startsWith('volume:') && volume !== null) {
        const value = Number(action.slice(7));
        if (Number.isFinite(value) && value >= 0 && value <= 1) {
          if (!audio) return rangeSet(level,value);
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

// Deliver a signal, never page data or commands. The page cannot call the
// handler in the isolated content world. Coalesce successive player changes.
final class PlayerSignals: NSObject, WKScriptMessageHandler {
  var changed: () -> Void = {}
  func install(in config: WKWebViewConfiguration) {
    let source = #"""
      (() => {
        if (!['https://deezer.com','https://www.deezer.com'].includes(location.origin)) return;
        let scheduled = false;
        const signal = () => {
          if (scheduled) return;
          scheduled = true;
          setTimeout(() => {
            scheduled = false;
            window.webkit.messageHandlers.playerChanged.postMessage('refresh');
          }, 140);
        };
        for (const type of ['play','pause','seeked','ended','loadedmetadata','volumechange','emptied'])
          document.addEventListener(type, ev => { if (ev.target instanceof HTMLMediaElement) signal() }, true);
        const selector = 'title,[data-testid="lyrics_active_line"],[data-testid="lyrics_line"],.lyrics-line,.player-bottom a,[data-testid="player"] a,[data-testid="queue_list"]';
        new MutationObserver(records => {
          for (const record of records) {
            const el = record.target.nodeType === 1 ? record.target : record.target.parentElement;
            if (el?.closest(selector)) { signal(); return; }
          }
        }).observe(document.documentElement, {subtree:true, childList:true, characterData:true,
           attributes:true,attributeFilter:['aria-current','href','data-testid']});
        signal();
      })()
      """#
    let world = WKContentWorld.world(name: "TittPlayer")
    config.userContentController.add(self, contentWorld: world, name: "playerChanged")
    config.userContentController.addUserScript(
      WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
    )
  }
  func userContentController(
    _ userContentController: WKUserContentController, didReceive message: WKScriptMessage
  ) {
    guard message.frameInfo.isMainFrame, message.body as? String == "refresh",
      let url = message.frameInfo.request.url, DeezerPage.allowed(url)
    else { return }
    changed()
  }
}

final class DeezerWindow: NSObject, WKNavigationDelegate {
  let signals = PlayerSignals()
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
    signals.install(in: config)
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
    if let web, let current = web.url, DeezerPage.allowed(current), let id = url.pathComponents.last
    {
      open()
      evaluate(DeezerPage.script("playlist:" + id)) { [weak self, weak web] result in
        if result != "ok", let web, self?.web === web, web.url == current {
          web.load(URLRequest(url: url))
        }
      }
    } else {
      open()
      web?.load(URLRequest(url: url))
    }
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
