import SwiftUI
import UniformTypeIdentifiers

struct LyricPanel: View {
  @ObservedObject var media: Media
  @Environment(\.accessibilityReduceMotion) var reduced
  @ViewState var error = ""
  var song: String { media.lyricKey }
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text("Paroles").font(.caption.bold()).foregroundStyle(.secondary)
        Spacer()
        if media.localLyrics[song] != nil {
          icon("trash", "Oublier les paroles locales") {
            media.localLyrics.removeValue(forKey: song)
          }
        }
        icon("doc.badge.plus", "Importer un fichier .lrc pour ce titre", choose).disabled(
          song.isEmpty || media.playback.elapsed == nil)
      }
      if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.orange).lineLimit(2) }
      if let lyrics = media.localLyrics[song], media.playback.elapsed != nil {
        TimelineView(
          .animation(minimumInterval: 0.15, paused: media.playback.playing != true || testing)
        ) { clock in
          let i = lyrics.current(media.position(at: clock.date) ?? 0)
          lines(i, lyrics)
        }
      } else if media.playback.lyric.isEmpty {
        Text(
          media.playback.elapsed == nil
            ? "Ouvre les paroles dans Deezer. L’import LRC nécessite la position du morceau."
            : "Ouvre les paroles dans Deezer ou importe un fichier LRC."
        ).foregroundStyle(.secondary)
        Button("Afficher le lecteur") { media.revealPlayer() }
      } else {
        lines(0, nil)
      }
    }.onChange(of: song) { error = "" }
  }
  func lines(_ index: Int, _ lyrics: Lyrics?) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      ForEach(-1...1, id: \.self) { offset in
        let n = index + offset
        let line = lyrics.flatMap { $0.lines.indices.contains(n) ? $0.lines[n] : nil }
        let fallback = [
          media.playback.previousLine, media.playback.lyric, media.playback.nextLine,
        ][offset + 1]
        let value = lyrics == nil ? fallback : line?.text ?? ""
        Text(value.isEmpty && offset == 0 ? "♪" : value)
          .font(.system(size: offset == 0 ? 16 : 13, weight: offset == 0 ? .bold : .medium))
          .foregroundStyle(.white.opacity(offset == 0 ? 1 : 0.47)).lineLimit(offset == 0 ? 2 : 1)
          .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
          .onTapGesture { if let line { media.perform(.seek(line.time)) } }
          .id(value).transition(
            .asymmetric(insertion: .offset(y: 8).combined(with: .opacity), removal: .opacity))
      }
    }.frame(maxHeight: .infinity).animation(
      reduced || testing ? nil : .spring(response: 0.3, dampingFraction: 0.88),
      value: lyrics == nil ? media.playback.lyric : String(index))
  }
  func choose() {
    let key = song
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [UTType(filenameExtension: "lrc") ?? .plainText, .plainText]
    panel.begin { result in
      guard result == .OK, let url = panel.url else { return }
      guard let handle = try? FileHandle(forReadingFrom: url) else {
        error = "Fichier inaccessible."
        return
      }
      defer { try? handle.close() }
      guard let data = try? handle.read(upToCount: 524289), data.count <= 524288,
        let raw = String(data: data, encoding: .utf8), let lyrics = Lyrics(raw)
      else {
        error = "LRC UTF-8 invalide ou supérieur à 512 Ko."
        return
      }
      guard key == media.lyricKey else {
        error = "Le morceau a changé."
        return
      }
      media.localLyrics[key] = lyrics
      error = ""
    }
  }
}
