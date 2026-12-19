import Foundation

struct Taxon: Codable, Identifiable {
  let comName, sciName, speciesCode, familyComName: String
  var id: String { speciesCode }
  init(comName: String, sciName: String, speciesCode: String, familyComName: String) {
    self.comName = comName
    self.sciName = sciName
    self.speciesCode = speciesCode
    self.familyComName = familyComName
  }
  init(_ bird: Bird) {
    self.init(
      comName: bird.name, sciName: bird.latin, speciesCode: bird.eBirdURL.lastPathComponent,
      familyComName: bird.family ?? "In your library")
  }
  func bird(id: Int) -> Bird {
    Bird(
      id: id, name: comName, latin: sciName, note: "", phrase: "", credits: "",
      eBirdURL: URL(string: "https://ebird.org/species")!.appendingPathComponent(speciesCode),
      family: familyComName)
  }
}

struct Catalog {
  private var index: [String: Taxon] = [:]
  init(_ taxa: [Taxon], library: [Bird]) {
    for t in taxa {
      index[BirdNames.normalized(t.comName)] = t
      index[BirdNames.normalized(t.sciName)] = t
    }
    let byCode = Dictionary(taxa.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    for b in library {
      let t =
        index[BirdNames.normalized(b.latin)] ?? byCode[b.eBirdURL.lastPathComponent]
        ?? Taxon(b)
      index[BirdNames.normalized(b.name)] = t
      index[BirdNames.normalized(b.latin)] = t
    }
  }
  func parse(_ input: String) -> (matches: [Taxon], unknown: [String]) {
    var seen = Set<String>()
    var matches = [Taxon]()
    var unknown = [String]()
    for line in input.split(whereSeparator: \.isNewline) {
      let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !text.isEmpty else { continue }
      if let t = index[BirdNames.normalized(text)]
        ?? BirdNames.resolve(text).flatMap({ index[BirdNames.normalized($0.name)] })
      {
        if seen.insert(t.id).inserted { matches.append(t) }
      } else {
        unknown.append(text)
      }
    }
    return (matches, unknown)
  }
  static func load() async throws -> [Taxon] {
    let file = songFolder.deletingLastPathComponent().appendingPathComponent("taxonomy.json")
    func decode(_ data: Data) throws -> [Taxon] {
      let rows = try JSONDecoder().decode([Taxon].self, from: data)
      guard !rows.isEmpty else { throw ImportIssue.server }
      return rows
    }
    if let cached = try? decode(Data(contentsOf: file)) { return cached }
    let url = URL(string: "https://api.ebird.org/v2/ref/taxonomy/ebird?fmt=json&cat=species")!
    let (data, _) = try await URLSession.shared.data(from: url)
    let result = try decode(data)
    try? FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? data.write(to: file, options: .atomic)
    return result
  }
}

struct StudySet: Codable, Identifiable {
  var id = UUID()
  var name: String
  var members: Set<Int>
}

struct BirdLibrary: Codable {
  var additions: [Bird] = []
  var sets: [StudySet] = []
  var selected: UUID?
  var birds: [Bird] { flock + additions }
  func existing(_ t: Taxon) -> Bird? {
    func matches(_ bird: Bird) -> Bool {
      bird.latin == t.sciName || bird.eBirdURL.lastPathComponent == t.id
    }
    return flock.first(where: matches) ?? additions.first(where: matches)
  }
  mutating func include(_ taxa: [Taxon]) -> [Bird] {
    var next = (additions.last?.id ?? 999) + 1
    return taxa.map { t in
      if let b = existing(t) { return b }
      let b = t.bird(id: next)
      next += 1
      additions.append(b)
      return b
    }
  }
}
