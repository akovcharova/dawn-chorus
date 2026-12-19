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
    rank =
      (kind == "song" ? 6 : 0) + (q == "A" ? 4 : 0) + (seconds <= 45 ? 2 : 0)
      + (ext == "mp3" ? 1 : 0)
    // Prefer isolated songs to recordings with other species in the background.
    if let also = x["also"] as? [String], also.contains(where: { !$0.isEmpty }) { rank -= 35 }
    if kind != "song" { rank -= 15 }
    record = Recording(id: id, species: b.id, author: field("rec"), license: lic, ext: ext)
  }
}
protocol SongProvider: Sendable {
  func search(_ bird: Bird, key: String) async throws -> [Candidate]
  func download(_ r: Recording) async throws
}
final class XCClient: NSObject, SongProvider, URLSessionTaskDelegate, @unchecked Sendable {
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
    let query = "sp:\"\(bird.latin)\" type:song q:\">C\""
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
  private let prefs: UserDefaults
  @Published var library: BirdLibrary {
    didSet {
      if let data = try? JSONEncoder().encode(library) { prefs.set(data, forKey: "birdLibrary") }
    }
  }
  var birds: [Bird] { library.birds }
  @Published private(set) var flags: Set<String>
  init(prefs: UserDefaults = .standard) {
    self.prefs = prefs
    library =
      prefs.data(forKey: "birdLibrary").flatMap {
        try? JSONDecoder().decode(BirdLibrary.self, from: $0)
      } ?? BirdLibrary()
    flags = Set(prefs.stringArray(forKey: "flaggedClips") ?? [])
  }
  func mark(_ url: URL, flagged: Bool) {
    if flagged { flags.insert(url.lastPathComponent) } else { flags.remove(url.lastPathComponent) }
    prefs.set(flags.sorted(), forKey: "flaggedClips")
    if !busy { message = "" }
  }
  func flagged(_ url: URL) -> Bool { flags.contains(url.lastPathComponent) }
  @Published var tracks = Recording.read()
  private func available(for bird: Bird) -> [URL] {
    let extra = tracks.filter { $0.species == bird.id }.map { $0.url }
    return (bird.hasStarter ? [bird.audio] : []) + extra
  }
  func songs(for bird: Bird) -> [URL] {
    available(for: bird).filter { !flagged($0) }
  }
  func excluded(for bird: Bird) -> [URL] {
    available(for: bird).filter(flagged)
  }
  func needed(for bird: Bird) -> Int {
    max(0, 3 + (bird.hasStarter ? 1 : 0) - songs(for: bird).count)
  }
  var missing: Int { birds.reduce(0) { $0 + needed(for: $1) } }
  var replacements: Int {
    birds.reduce(0) { $0 + min(needed(for: $1), excluded(for: $1).count) }
  }
  func accepts(_ candidate: Candidate) -> Bool {
    !flagged(candidate.record.url) && !tracks.contains { $0.id == candidate.record.id }
  }
  @Published var key = ""
  @Published var busy = false
  @Published var message = ""
  var task: Task<Void, Never>?
  func fetch(
    scope: [Bird]? = nil, photos: Bool = false, replaceOnly: Bool = false,
    provider: any SongProvider = XCClient.shared
  ) {
    let secret = key.trimmingCharacters(in: .whitespacesAndNewlines)
    key = ""
    guard (!secret.isEmpty || photos) && !busy else { return }
    busy = true
    task = Task {
      defer {
        busy = false
        task = nil
      }
      do {
        var allowPhotos = photos
        for b in scope ?? birds {
          try Task.checkCancellation()
          if allowPhotos && !b.hasPhoto {
            message = "Finding a photo of " + b.name + "…"
            do { try await Commons.download(b) } catch ImportIssue.limit {
              allowPhotos = false
            } catch { try Task.checkCancellation() }
          }
          if secret.isEmpty { continue }
          let limit = replaceOnly ? min(needed(for: b), excluded(for: b).count) : needed(for: b)
          guard limit > 0 else { continue }
          var remaining = limit
          message = "Finding songs for " + b.name + "…"
          var options = try await provider.search(b, key: secret).filter { c in
            accepts(c)
          }
          var tries = 0
          while remaining > 0 && needed(for: b) > 0 && !options.isEmpty && tries < 8 {
            try Task.checkCancellation()
            let authors = Set(tracks.filter { $0.species == b.id }.map { $0.author })
            func score(_ c: Candidate) -> Int {
              c.rank - (authors.contains(c.record.author) ? 12 : 0)
            }
            let idx = options.indices.max { score(options[$0]) < score(options[$1]) }!
            let rCandidate = options.remove(at: idx)
            let r = rCandidate.record
            guard accepts(rCandidate) else { continue }
            tries += 1
            do { try await provider.download(r) } catch ImportIssue.server { continue }
            tracks.append(r)
            remaining -= 1
          }
        }
        if photos {
          let incomplete = (scope ?? birds).filter { !$0.hasPhoto || needed(for: $0) > 0 }
          message =
            incomplete.isEmpty
            ? "Your study set is ready offline."
            : "Missing photos or songs for " + incomplete.map(\.name).joined(separator: ", ")
              + ". Retry later via Edit set."
        } else if replaceOnly {
          message =
            replacements == 0
            ? "Replacements ready. Flagged clips stay out of practice."
            : "Some replacements are still missing. Try again later."
        } else {
          message =
            (scope ?? birds).allSatisfy { needed(for: $0) == 0 }
            ? "All songs are ready offline." : "Some songs are still missing. Try again later."
        }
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
