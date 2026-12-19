import Foundation
import TabularData

enum AlphaCodes {
  static let source = URL(string: "https://birdpop.org/docs/misc/IBPAOU.zip")!
  static let cache = songFolder.deletingLastPathComponent().appendingPathComponent(
    "alpha-codes.json")

  static func parse(_ csv: Data) throws -> [String: String] {
    let rows = try DataFrame(
      csvData: csv, columns: ["SPEC", "COMMONNAME"],
      types: ["SPEC": .string, "COMMONNAME": .string])
    var result: [String: String] = [:]
    for row in rows.rows {
      guard let code = row["SPEC"] as? String, code.count == 4,
        code.allSatisfy({ $0.isASCII && $0.isUppercase }),
        let name = row["COMMONNAME"] as? String, !name.isEmpty
      else { continue }
      result[code] = name
    }
    guard !result.isEmpty else { throw ImportIssue.server }
    return result
  }

  static func unpack(_ archive: URL) throws -> [String: String] {
    // Read CSV bytes only. Never extract archive-controlled paths to disk.
    let unzip = Process()
    unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
    unzip.arguments = ["-p", archive.path, "*.csv"]
    let pipe = Pipe()
    unzip.standardOutput = pipe
    unzip.standardError = FileHandle.nullDevice
    try unzip.run()
    var csv = Data()
    while csv.count < 1_000_000, let chunk = try pipe.fileHandleForReading.read(upToCount: 65536),
      !chunk.isEmpty
    {
      csv.append(chunk)
    }
    try pipe.fileHandleForReading.close()
    unzip.waitUntilExit()
    guard unzip.terminationStatus == 0, csv.count < 1_000_000 else { throw ImportIssue.server }
    return try parse(csv)
  }

  static func load(from file: URL = cache) async throws -> [String: String] {
    if let data = try? Data(contentsOf: file),
      let saved = try? JSONDecoder().decode([String: String].self, from: data), !saved.isEmpty
    {
      return saved
    }
    let (archive, response) = try await URLSession.shared.download(from: source)
    defer { try? FileManager.default.removeItem(at: archive) }
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ImportIssue.server }
    let names = try unpack(archive)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(names).write(to: file, options: .atomic)
    return names
  }
}
