import AVFoundation
import SwiftUI

let root = Bundle.main.resourceURL!
struct Bird: Codable, Identifiable {
  var id: Int, name: String, latin: String, note: String, phrase: String, credits: String
  let eBirdURL: URL
  var family: String?
  var photoURL: URL {
    let bundled = root.appendingPathComponent("\(id).jpg")
    return FileManager.default.fileExists(atPath: bundled.path) ? bundled : localPhoto
  }
  var localPhoto: URL {
    songFolder.deletingLastPathComponent().appendingPathComponent("Photos/\(id).jpg")
  }
  var hasPhoto: Bool { FileManager.default.fileExists(atPath: photoURL.path) }
  var photo: Image {
    if let image = NSImage(contentsOf: photoURL) {
      return Image(nsImage: image)
    }
    return Image(systemName: "bird.fill")
  }
  var hasStarter: Bool { FileManager.default.fileExists(atPath: audio.path) }
  var audio: URL { root.appendingPathComponent("\(id).mp3") }
}
let flock = try! JSONDecoder().decode(
  [Bird].self, from: Data(contentsOf: root.appendingPathComponent("birds.json")))

// Four-letter English alpha codes from the 2026 IBP/AOS list. See CREDITS.md.
enum BirdNames {
  private static let names = try! JSONDecoder().decode(
    [String: String].self,
    from: Data(contentsOf: root.appendingPathComponent("alpha-codes.json")))
  static func normalized(_ name: String) -> String {
    name.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")
    )
    .split { $0.isWhitespace || "-‐‑–’'".contains($0) }.joined()
  }
  private static let byName = Dictionary(
    names.map { (normalized($0.value), $0.key) },
    uniquingKeysWith: { first, _ in first })
  static func resolve(_ input: String) -> (code: String, name: String)? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let upper = text.uppercased()
    if let name = names[upper] { return (upper, name) }
    guard let code = byName[normalized(text)], let name = names[code] else { return nil }
    return (code, name)
  }
}
extension Bird {
  var code: String { BirdNames.resolve(name)?.code ?? "" }
}
