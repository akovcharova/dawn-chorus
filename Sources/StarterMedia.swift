import Foundation

struct StarterMedia: Decodable {
  struct Credit: Decodable {
    let author, license: String
    let url, terms: URL
  }
  let id: Int
  let photo, song: Credit
  let key: String
  let offset: Double
  let volume: Float
  var audio: URL { Self.folder.appendingPathComponent("\(id).mp3") }
  var picture: URL { Self.folder.appendingPathComponent("\(id).jpg") }
  static let folder = root.appendingPathComponent("Starter")
  static let bundled: [Int: StarterMedia] = {
    guard FileManager.default.fileExists(atPath: folder.path) else { return [:] }
    let entries = try! JSONDecoder().decode(
      [StarterMedia].self,
      from: Data(contentsOf: root.appendingPathComponent("starter.json")))
    return Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
  }()
}
