import AVFoundation
import SwiftUI

let root = Bundle.main.resourceURL!
struct ListeningGuide: Decodable {
  let name: String
  let mnemonic: String
  let tip: String?

  static let entries = try! JSONDecoder().decode(
    [String: ListeningGuide].self,
    from: Data(contentsOf: root.appendingPathComponent("mnemonics.json")))
}

struct Bird: Codable, Identifiable {
  var id: Int, name: String, latin: String
  // Resolve at display time so previously saved birds pick up new notes after an update.
  var phrase: String { ListeningGuide.entries[latin]?.mnemonic ?? "" }
  var note: String { ListeningGuide.entries[latin]?.tip ?? "" }
  let eBirdURL: URL
  var family: String?
  var photoURL: URL {
    if let starter = StarterMedia.bundled[id] { return starter.picture }
    return songFolder.deletingLastPathComponent().appendingPathComponent("Photos/\(id).jpg")
  }
  var hasPhoto: Bool { FileManager.default.fileExists(atPath: photoURL.path) }
  var photo: Image {
    if let image = NSImage(contentsOf: photoURL) {
      return Image(nsImage: image)
    }
    return Image(systemName: "bird.fill")
  }
}
let flock = try! JSONDecoder().decode(
  [Bird].self, from: Data(contentsOf: root.appendingPathComponent("birds.json")))

enum BirdNames {
  @MainActor private static var names: [String: String] = [:]
  @MainActor private static var byName: [String: String] = [:]
  @MainActor static func install(_ entries: [String: String]) {
    names = entries
    byName = Dictionary(
      entries.map { (normalized($0.value), $0.key) }, uniquingKeysWith: { first, _ in first })
  }
  static func normalized(_ name: String) -> String {
    name.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")
    )
    .split { $0.isWhitespace || "-‐‑–’'".contains($0) }.joined()
  }
  @MainActor static func resolve(_ input: String) -> (code: String, name: String)? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let upper = text.uppercased()
    if let name = names[upper] { return (upper, name) }
    guard let code = byName[normalized(text)], let name = names[code] else { return nil }
    return (code, name)
  }
}
extension Bird {
  @MainActor var code: String { BirdNames.resolve(name)?.code ?? "" }
}
