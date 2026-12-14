import AVFoundation
import SwiftUI

let root = Bundle.main.resourceURL!
struct Bird: Codable, Identifiable {
  var id: Int, name: String, latin: String, note: String, phrase: String, credits: String
  var photoURL: URL { root.appendingPathComponent("\(id).jpg") }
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
