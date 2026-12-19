import AppKit

struct PhotoCredit: Codable {
  let source: URL
  let artist, license: String
}

extension Bird {
  var photoCredit: PhotoCredit? {
    guard photoURL == localPhoto,
      let data = try? Data(contentsOf: localPhoto.appendingPathExtension("json"))
    else { return nil }
    return try? JSONDecoder().decode(PhotoCredit.self, from: data)
  }
}

enum Commons {
  private static func page(host: String, title: String, parameters: [String: String]) async throws
    -> [String: Any]
  {
    var url = URLComponents(string: "https://\(host)/w/api.php")!
    let query = parameters.merging(["titles": title, "format": "json", "action": "query"]) {
      _, value in value
    }
    url.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
    let bytes = try await request(url.url!)
    guard let object = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
      let results = object["query"] as? [String: Any],
      let pages = results["pages"] as? [String: [String: Any]], let page = pages.values.first
    else { throw ImportIssue.server }
    return page
  }
  private static func request(_ url: URL) async throws -> Data {
    try await Task.sleep(nanoseconds: 400_000_000)
    var request = URLRequest(url: url, timeoutInterval: 25)
    request.setValue(
      "DawnChorus/2.0 (personal macOS bird study; Wikimedia Commons)",
      forHTTPHeaderField: "User-Agent")
    let (data, response) = try await URLSession.shared.data(for: request)
    if (response as? HTTPURLResponse)?.statusCode == 429 { throw ImportIssue.limit }
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ImportIssue.server }
    return data
  }
  static func photo(for bird: Bird) async throws -> (Data, PhotoCredit) {
    let article = try await page(
      host: "en.wikipedia.org", title: bird.latin,
      parameters: ["redirects": "1", "prop": "pageimages", "piprop": "name", "pilicense": "free"])
    guard let file = article["pageimage"] as? String,
      ["jpg", "jpeg"].contains((file as NSString).pathExtension.lowercased())
    else { throw ImportIssue.server }
    let result = try await page(
      host: "commons.wikimedia.org", title: "File:" + file,
      parameters: ["prop": "imageinfo", "iiprop": "url|extmetadata", "iiurlwidth": "960"])
    guard let info = (result["imageinfo"] as? [[String: Any]])?.first,
      let link = info["descriptionurl"] as? String, let source = URL(string: link),
      source.host == "commons.wikimedia.org",
      let metadata = info["extmetadata"] as? [String: [String: Any]],
      let path = info["thumburl"] as? String, let url = URL(string: path), url.scheme == "https",
      ["upload.wikimedia.org", "thumb.wikimedia.org"].contains(url.host ?? "")
    else { throw ImportIssue.server }
    let artist = (metadata["Artist"]?["value"] as? String ?? "Wikimedia Commons")
      .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let license = metadata["LicenseShortName"]?["value"] as? String ?? "License on Commons"
    let data = try await request(url)
    guard data.starts(with: [0xff, 0xd8]), NSImage(data: data)?.isValid == true else {
      throw ImportIssue.server
    }
    return (data, PhotoCredit(source: source, artist: artist, license: license))
  }
  static func download(_ bird: Bird) async throws {
    let (data, credit) = try await photo(for: bird)
    try Task.checkCancellation()
    let url = bird.localPhoto
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(credit).write(to: url.appendingPathExtension("json"), options: .atomic)
    try data.write(to: url, options: .atomic)
  }
}
