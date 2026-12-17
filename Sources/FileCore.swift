import Foundation

enum VideoFileError: LocalizedError {
  case address
  case redirect
  case status(Int)
  case response
  case type
  case media
  case range
  case export

  var errorDescription: String? {
    switch self {
    case .address: return "Utilise un lien vidéo direct en HTTPS."
    case .redirect: return "Le renvoi vers cette adresse a été refusé."
    case .status(let status): return "Le serveur a répondu avec le code \(status)."
    case .response: return "Réponse incomplète du serveur."
    case .type: return "Le lien doit fournir une vidéo directe MP4 ou MOV."
    case .media: return "Cette vidéo est illisible ou protégée."
    case .range: return "Choisis un début et une fin dans la durée de la vidéo."
    case .export: return "Ce format vidéo ne peut pas être découpé."
    }
  }
}

struct VideoLink {
  let url: URL

  init(_ value: String) throws {
    let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let components = URLComponents(string: value),
      let url = components.url, Self.permits(url)
    else { throw VideoFileError.address }
    self.url = url
  }

  static func permits(_ url: URL) -> Bool {
    guard !url.isFileURL, let scheme = url.scheme?.lowercased(),
      scheme == "https", let host = url.host, !host.isEmpty
    else { return false }
    return url.user == nil && url.password == nil
  }

  func redirected(to destination: URL, from source: URL?) -> Bool {
    Self.permits(destination)
      && ((source ?? url).scheme?.lowercased() != "https"
        || destination.scheme?.lowercased() == "https")
  }

  func fileExtension(_ response: URLResponse) throws -> String {
    guard let response = response as? HTTPURLResponse else { throw VideoFileError.response }
    guard response.statusCode == 200 else { throw VideoFileError.status(response.statusCode) }
    guard let receivedURL = response.url, Self.permits(receivedURL) else {
      throw VideoFileError.response
    }
    switch response.mimeType?.lowercased() {
    case "video/mp4": return "mp4"
    case "video/quicktime": return "mov"
    case "video/x-m4v", "video/m4v": return "m4v"
    case nil, "application/octet-stream", "binary/octet-stream":
      let ext = receivedURL.pathExtension.lowercased()
      guard Self.extensions.contains(ext) else { throw VideoFileError.type }
      return ext
    default: throw VideoFileError.type
    }
  }

  static let extensions = ["mp4", "mov", "m4v"]

  static func fileName(_ url: URL, ext: String, trimmed: Bool = false) -> String {
    let base = url.deletingPathExtension().lastPathComponent
    let forbidden = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\:"))
    let cleaned = base.components(separatedBy: forbidden).joined(separator: "-")
      .trimmingCharacters(
        in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
    let title = cleaned.isEmpty || cleaned == "/" ? "Vidéo" : String(cleaned.prefix(45))
    let operation = trimmed ? "-extrait" : ""
    return title + operation + "-" + UUID().uuidString.lowercased() + "." + ext
  }

  static func hasMediaHeader(_ data: Data) -> Bool {
    guard data.count >= 8 else { return false }
    let atom = String(bytes: data[4..<8], encoding: .ascii)
    return ["ftyp", "moov", "mdat", "wide", "free", "skip"].contains(atom)
  }
}

struct VideoTransfer {
  let received: Int64
  let expected: Int64

  var fraction: Double? {
    guard expected > 0 else { return nil }
    return min(1, max(0, Double(received) / Double(expected)))
  }
}

struct VideoCut {
  let start: Double
  let end: Double

  init(start: Double, end: Double, duration: Double) throws {
    guard start.isFinite, end.isFinite, duration.isFinite,
      start >= 0, end > start, end <= duration
    else { throw VideoFileError.range }
    self.start = start
    self.end = end
  }
}

enum FileTarget: Int, CaseIterable {
  case pocket, airDrop, convert
  static func at(x: CGFloat, y: CGFloat, width: CGFloat, top: CGFloat, height: CGFloat) -> Self {
    guard x.isFinite, width > 64, y >= top + 4, y < height - 61, x >= 32, x < width - 32 else {
      return .pocket
    }
    let ratio = (x - 32) / (width - 64)
    return ratio < 1 / 3 ? .pocket : ratio < 2 / 3 ? .airDrop : .convert
  }
}
