import AVFoundation
import SwiftUI

private struct FakeSongs: SongProvider {
  let options: [Candidate]
  func search(_ bird: Bird, key: String) async throws -> [Candidate] {
    assert(bird.id == 0)
    return options
  }
  func download(_ r: Recording) async throws { assert(r.id == "70000") }
}

@main struct Test {
  @MainActor static func main() async throws {
    let testPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    let g = Session(prefs: testPrefs)
    g.collection.tracks = []
    if !flock[0].hasStarter { assert(g.pick(flock[0], prefs: testPrefs) == nil) }
    var row: [String: Any] = [
      "id": "75501", "gen": "Cardinalis", "sp": "cardinalis", "q": "A", "type": "song",
      "rec": "Sample", "file": "https://xeno-canto.org/75501/download", "file-name": "test.mp3",
      "lic": "https://creativecommons.org/licenses/by-nc-sa/4.0/", "length": "0:40",
    ]
    assert(Candidate(row, flock[0]) == nil)
    row["id"] = "70000"
    assert(Candidate(row, flock[0]) != nil)
    assert(Candidate(row, flock[1]) == nil)
    g.collection.tracks = (1...3).map {
      Recording(id: String($0), species: 0, author: "Sample", license: "", ext: "mp3")
    }
    let count = g.collection.songs(for: flock[0]).count
    let results = (1...(count * 10)).map { _ in g.pick(flock[0], prefs: testPrefs)! }
    for i in 1..<results.count { assert(results[i] != results[i - 1]) }
    for i in stride(from: 0, to: results.count, by: count) {
      assert(Set(results[i..<i + count]).count == count)
    }
    let clip = g.collection.tracks[0].url
    g.selected = clip
    g.tried = true
    let reviews = g.history[0]?.visits
    g.flagCurrent()
    assert(g.selected == nil && g.total == 0 && reviews == g.history[0]?.visits)
    assert(CollectionModel(prefs: testPrefs).flagged(clip))
    for _ in 0..<12 { assert(g.pick(flock[0], prefs: testPrefs) != clip) }
    g.undoFlag()
    assert(g.selected == clip && g.collection.replacements == 0)
    if flock[0].hasStarter {
      g.selected = flock[0].audio
      g.flagCurrent()
      assert(
        g.collection.replacements == 1
          && !g.collection.songs(for: flock[0]).contains(flock[0].audio))
      g.undoFlag()
    }
    g.selected = clip
    g.flagCurrent()
    let clean = Candidate(row, flock[0])!
    row["id"] = "1"
    let old = Candidate(row, flock[0])!
    row["id"] = "70001"
    row["also"] = ["Other bird"]
    let noisy = Candidate(row, flock[0])!
    assert(g.collection.replacements == 1)
    g.collection.key = "test"
    g.collection.fetch(replaceOnly: true, provider: FakeSongs(options: [old, noisy, clean]))
    await g.collection.task?.value
    assert(g.collection.key.isEmpty && g.collection.replacements == 0)
    assert(g.collection.songs(for: flock[0]).count == count)
    assert(!g.collection.songs(for: flock[0]).contains(clip))
    for u in g.collection.songs(for: flock[0]) { g.collection.mark(u, flagged: true) }
    assert(g.pick(flock[0], prefs: testPrefs) == nil)
    g.active = [0, 1]
    g.collection.tracks.append(
      Recording(id: "555", species: 1, author: "Sample", license: "", ext: "mp3"))
    g.start()
    assert(g.bird.id == 1)
    for u in g.collection.excluded(for: flock[0]) { g.collection.mark(u, flagged: false) }
    assert(g.collection.flags.isEmpty)
    g.collection.tracks = []
    g.active = starters
    g.start()
    g.rate(1, save: false)
    let add = Set(g.upcoming.map(\.id))
    assert(add == [5, 7])
    g.change(starters.union(add), prefs: testPrefs)
    g.finishEditing()
    assert(g.total == 1 && add.contains(g.bird.id))
    assert(loadBirds(testPrefs) == starters.union(add))
    g.change([14], prefs: testPrefs)
    g.finishEditing()
    assert(g.bird.id == 14 && g.choices.count == 1)
    g.change([], prefs: testPrefs)
    assert(g.active == [14])
    g.change([7, 12, 13], prefs: testPrefs)
    g.finishEditing()
    assert(loadBirds(testPrefs) == [7, 12, 13])
    assert(g.choices.count == 3 && g.active.contains(g.bird.id))
    g.active = starters
    for bird in flock {
      if FileManager.default.fileExists(atPath: bird.photoURL.path) {
        assert(NSImage(contentsOf: bird.photoURL)?.isValid == true)
      }
      _ = bird.photo
      if bird.hasStarter {
        let p = try AVAudioPlayer(contentsOf: bird.audio)
        assert(p.duration > 2)
      }
    }
    for index in 0..<100 {
      g.active = Set(flock.shuffled().prefix(1 + index % flock.count).map(\.id))
      g.start()
      for n in 0..<10 {
        assert(
          g.choices.count == min(4, g.active.count)
            && Set(g.choices.map(\.id)).isSubset(of: g.active)
            && g.choices.contains { $0.id == g.bird.id })
        assert(!g.shown && !g.hint && g.total == n)
        g.rate(Int.random(in: 0...2), save: false)
      }
      assert(g.total == 10)
    }
    print("Passed flags, replacement, rotation, bird selection, assets and 100 practice rounds.")
  }
}
