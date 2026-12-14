import AVFoundation
import SwiftUI

let songFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
  .appendingPathComponent("Dawn Chorus/Songs", isDirectory: true)
struct Recording: Codable, Identifiable {
  let id: String, species: Int, author: String, license: String, ext: String
  var url: URL { songFolder.appendingPathComponent("XC" + id + "." + ext) }
  var source: URL { URL(string: "https://xeno-canto.org/" + id)! }
  static func read() -> [Recording] {
    let files =
      (try? FileManager.default.contentsOfDirectory(at: songFolder, includingPropertiesForKeys: nil))
      ?? []
    return files.filter { $0.pathExtension == "json" }.compactMap { file -> Recording? in
      guard let r = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: file)),
        FileManager.default.fileExists(atPath: r.url.path)
      else { return nil }
      return r
    }
  }
}
enum ImportIssue: Error { case key, limit, server, storage, blocked }
struct Candidate {
  var record: Recording
  var rank: Int
  init?(_ x: [String: Any], _ b: Bird) {
    func field(_ k: String) -> String {
      (x[k] as? String) ?? (x[k] as? NSNumber)?.stringValue ?? ""
    }
    let id = field("id")
    let kind = field("type").lowercased()
    let q = field("q")
    guard Int(id) != nil, !b.credits.contains("XC" + id + "."),
      field("gen") + " " + field("sp") == b.latin, kind.contains("song"), !kind.contains("subsong"),
      ["A", "B"].contains(q), field("file").hasSuffix("/download"),
      !field("rec").isEmpty
    else { return nil }
    var lic = field("lic").replacingOccurrences(of: "http://", with: "https://")
    if lic.hasPrefix("//") { lic = "https:" + lic }
    guard lic.hasPrefix("https://creativecommons.org/"), URL(string: lic) != nil,
      !lic.contains("-nd")
    else { return nil }
    let ext = (field("file-name") as NSString).pathExtension.lowercased()
    guard ["mp3", "wav", "m4a", "flac"].contains(ext) else { return nil }
    let seconds = field("length").split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
    guard seconds >= 6 && seconds <= 100 else { return nil }
    let east = (Double(field("lon")) ?? -180) > -95
    rank =
      (east ? 10 : 0) + (kind == "song" ? 6 : 0) + (q == "A" ? 4 : 0) + (seconds <= 45 ? 2 : 0)
      + (ext == "mp3" ? 1 : 0)
    if let also = x["also"] as? [String], also.contains(where: { !$0.isEmpty }) { rank -= 4 }
    record = Recording(id: id, species: b.id, author: field("rec"), license: lic, ext: ext)
  }
}
final class XCClient: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  static let shared = XCClient()
  private lazy var session = URLSession(
    configuration: .ephemeral, delegate: self, delegateQueue: nil)
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    let allowed = task.originalRequest?.url?.query == nil && request.url?.scheme == "https"
    completionHandler(allowed ? request : nil)
  }
  func request(_ url: URL, api: Bool) async throws -> Data {
    try await Task.sleep(nanoseconds: 600_000_000)
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 40)
    req.setValue(
      "DawnChorus/1.1 (macOS; personal bird song study)", forHTTPHeaderField: "User-Agent")
    let (data, response) = try await session.data(for: req)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    if status == 429 { throw ImportIssue.limit }
    if api && [400, 401].contains(status) { throw ImportIssue.key }
    if api && status == 403 { throw ImportIssue.blocked }
    guard status == 200 else { throw ImportIssue.server }
    return data
  }
  func search(_ bird: Bird, key: String) async throws -> [Candidate] {
    var parts = URLComponents(string: "https://xeno-canto.org/api/3/recordings")!
    let query = "sp:\"\(bird.latin)\" cnt:\"United States\" type:song q:\">C\""
    parts.queryItems = [
      URLQueryItem(name: "query", value: query), URLQueryItem(name: "per_page", value: "250"),
      URLQueryItem(name: "key", value: key),
    ]
    parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(
      of: "+", with: "%2B")
    let data = try await request(parts.url!, api: true)
    guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
      let rows = obj["recordings"] as? [[String: Any]]
    else { throw ImportIssue.server }
    return rows.compactMap { Candidate($0, bird) }.shuffled()
  }
  func download(_ r: Recording) async throws {
    let bytes = try await request(r.source.appendingPathComponent("download"), api: false)
    try Task.checkCancellation()
    guard let p = try? AVAudioPlayer(data: bytes), p.duration >= 5, p.prepareToPlay() else {
      throw ImportIssue.server
    }
    do {
      try FileManager.default.createDirectory(at: songFolder, withIntermediateDirectories: true)
      try bytes.write(to: r.url, options: .atomic)
      try JSONEncoder().encode(r).write(
        to: r.url.deletingPathExtension().appendingPathExtension("json"), options: .atomic)
    } catch { throw ImportIssue.storage }
  }
}
@MainActor final class CollectionModel: ObservableObject {
  @Published var tracks = Recording.read()
  func songs(for bird: Bird) -> [URL] {
    let extra = tracks.filter { $0.species == bird.id }.map { $0.url }
    return bird.hasStarter ? [bird.audio] + extra : extra
  }
  @Published var key = ""
  @Published var busy = false
  @Published var message = ""
  var task: Task<Void, Never>?
  func fetch() {
    let secret = key.trimmingCharacters(in: .whitespacesAndNewlines)
    key = ""
    guard !secret.isEmpty && !busy else { return }
    busy = true
    task = Task {
      defer {
        busy = false
        task = nil
      }
      do {
        for b in flock {
          var saved = tracks.filter { $0.species == b.id }
          if saved.count >= 3 { continue }
          message = "Finding songs for " + b.name + "…"
          var options = try await XCClient.shared.search(b, key: secret).filter { c in
            !tracks.contains { $0.id == c.record.id }
          }
          var tries = 0
          while saved.count < 3 && !options.isEmpty && tries < 8 {
            try Task.checkCancellation()
            let authors = Set(saved.map { $0.author })
            func score(_ c: Candidate) -> Int {
              c.rank - (authors.contains(c.record.author) ? 12 : 0)
            }
            let idx = options.indices.max { score(options[$0]) < score(options[$1]) }!
            let r = options.remove(at: idx).record
            tries += 1
            do { try await XCClient.shared.download(r) } catch ImportIssue.server { continue }
            tracks.append(r)
            saved.append(r)
          }
        }
        message =
          tracks.count == flock.count * 3
          ? "All songs are ready offline."
          : "Some birds have fewer than three new songs. You can retry later."
      } catch ImportIssue.key {
        message = "Xeno-canto rejected the request. Check your API key and try again."
      } catch ImportIssue.limit {
        message = "Xeno-canto asked us to pause. Retry later to resume."
      } catch ImportIssue.blocked {
        message = "Access denied. Check your key and connection."
      } catch ImportIssue.storage {
        message = "Couldn’t save songs. Check your free disk space."
      } catch {
        message =
          Task.isCancelled
          ? "Stopped. Finished downloads are saved."
          : "Couldn’t reach Xeno-canto. Check your connection and retry."
      }
    }
  }
}
