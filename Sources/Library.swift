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
      id: id, name: comName, latin: sciName, note: "", phrase: "",
      eBirdURL: URL(string: "https://ebird.org/species")!.appendingPathComponent(speciesCode),
      family: familyComName)
  }
}

struct Catalog {
  private var index: [String: Taxon] = [:]
  private var codes: [String: Taxon] = [:]
  private var maxWords = 1
  init(_ taxa: [Taxon], library: [Bird]) {
    for t in taxa {
      index[BirdNames.normalized(t.comName)] = t
      index[BirdNames.normalized(t.sciName)] = t
    }
    codes = Dictionary(taxa.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    for b in library {
      let t =
        index[BirdNames.normalized(b.latin)] ?? codes[b.eBirdURL.lastPathComponent]
        ?? Taxon(b)
      codes[b.eBirdURL.lastPathComponent] = t
      index[BirdNames.normalized(b.name)] = t
      index[BirdNames.normalized(b.latin)] = t
    }
    for t in codes.values {
      maxWords = max(maxWords, t.comName.split { !$0.isLetter }.count, 2)
    }
  }
  // A normal pasted list may contain short codes. In a browser page those can
  // be navigation labels or place names, so use catalog names and links only.
  static func looksLikePage(_ text: String) -> Bool {
    text.range(
      of:
        #"(?im)\bebird\b|^\s*(?:count|observer|location|date)\s*:|\bbird list\b|\bmerlin bird id\b|^\s*(?:species count|last seen|checklists|observers)\s*$|\S\t+\S|^\s*\d+[.)]?\s+\p{L}"#,
      options: .regularExpression) != nil
  }

  func pageSpecies(_ text: String, html: String = "") -> [Taxon] {
    var seen = Set<String>()
    var result = [Taxon]()
    func add(_ bird: Taxon) {
      if seen.insert(bird.id).inserted { result.append(bird) }
    }

    // Match species destinations in browser HTML or Markdown. Never load the links.
    let links = try! NSRegularExpression(
      pattern:
        #"(?i)(?:\bhref\s*=\s*["']|\]\()(?:https?://(?:www\.)?ebird\.org)?/(?:[a-z0-9-]+/)?species/([a-z0-9]+)(?=[/"'?#)])"#
    )
    for source in [html, text] where !source.isEmpty {
      for link in links.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
        if let range = Range(link.range(at: 1), in: source),
          let bird = codes[source[range].lowercased()]
        {
          add(bird)
        }
      }
    }

    for row in text.split(whereSeparator: \.isNewline) {
      let line = row.trimmingCharacters(in: .whitespaces)
      if line.contains("://") || line.localizedCaseInsensitiveContains("Merlin Bird ID")
        || line.range(of: #"(?i)^(count|date|observer|location)\s*:"#, options: .regularExpression)
          != nil
      {
        continue
      }
      // Browser copies can run a common name directly into the italic scientific name.
      let spaced = line.replacingOccurrences(
        of: #"(?<=\p{Ll})(?=\p{Lu})"#, with: " ", options: .regularExpression)
      let words = spaced.split { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "’" }
        .map { BirdNames.normalized(String($0)) }.filter { !$0.isEmpty }
      var start = 0
      while start < words.count {
        var key = ""
        var best: (Taxon, Int)?
        for end in start..<min(start + maxWords, words.count) {
          key += words[end]
          if let bird = index[key] {
            // Single-word birds can also be surnames or product names.
            if start == end && start > 0 && Int(words[start - 1]) == nil
              && words[start - 1] != "species"
            {
              continue
            }
            if key == "merlin" && end + 1 < words.count
              && ["bird", "app", "id"].contains(words[end + 1])
            {
              continue
            }
            best = (bird, end + 1)
          }
        }
        if let (bird, next) = best {
          add(bird)
          start = next
        } else {
          start += 1
        }
      }
    }
    return result
  }
  @MainActor func parse(_ input: String) -> (matches: [Taxon], unknown: [String]) {
    if Self.looksLikePage(input) { return (pageSpecies(input), []) }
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

enum BeginnerSet {
  static let list = flock.map(\.name).joined(separator: "\n")
  static func name(in library: BirdLibrary) -> String {
    let base = "Eastern US beginners"
    var name = base
    var number = 2
    while library.sets.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
      name = "\(base) \(number)"
      number += 1
    }
    return name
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
