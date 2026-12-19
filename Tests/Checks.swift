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
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let typedPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    let typedLog = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let typed = Session(prefs: typedPrefs, logURL: typedLog, recordings: folder)
    let expected = "NOCA AMRO MODO BCCH WTSP CARW EATO SOSP HOFI BAOR WOTH CHSP REVI".split(
      separator: " "
    ).map(String.init)
    // Offline fixtures exercise code support without a downloaded catalog.
    typed.active = [0]
    typed.start()
    typed.input = "Northern Cardinal"
    typed.submitRecall()
    assert(typed.correct && BirdNames.resolve("NOCA") == nil)
    let sample = "SPEC,COMMONNAME,EXTRA\r\nBLJA,Blue Jay,\"a,b\"\r\nOU,Ou,x\r\n"
    var codes = try AlphaCodes.parse(Data(sample.utf8))
    assert(codes == ["BLJA": "Blue Jay"])
    let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: cache) }
    try JSONEncoder().encode(codes).write(to: cache)
    let restoredCodes = try await AlphaCodes.load(from: cache)
    assert(restoredCodes == codes)
    assert(
      !FileManager.default.fileExists(atPath: root.appendingPathComponent("alpha-codes.json").path))
    for (code, bird) in zip(expected, flock) { codes[code] = bird.name }
    BirdNames.install(codes)
    assert(flock.map(\.code) == expected)
    let species =
      "norcar amerob moudov bkcchi whtspa carwre eastow sonspa houfin balori woothr chispa reevir"
      .split(separator: " ")
    assert(
      flock.map { $0.eBirdURL.absoluteString } == species.map { "https://ebird.org/species/" + $0 })
    for b in flock {
      for value in [
        b.code.lowercased(), b.name.uppercased(), b.name.replacingOccurrences(of: "-", with: " "),
      ] {
        typed.active = [b.id]
        typed.start()
        let before = typed.schedule.turn
        for bad in ["ZZZZ", "a robin typo", "", "AMR"] {
          typed.input = bad
          typed.submitRecall()
          assert(
            typed.unknownGuess && !typed.shown && typed.guess == nil
              && typed.schedule.turn == before)
        }
        typed.input = "  " + value + "  "
        typed.submitRecall()
        typed.submitRecall()
        assert(typed.correct && typed.shown && !typed.unknownGuess && typed.typedAnswer)
        assert(typed.schedule.turn == before + 1 && typed.history[b.id]?.recent.last == true)
        typed.advanceChoice(autoplay: false)
        assert(typed.recallCount == [1, 0] && typed.input.isEmpty && !typed.shown)
      }
    }
    typed.active = [0]
    typed.start()
    for value in ["blja", "American Robin", "black capped chickadee"] {
      typed.input = value
      typed.submitRecall()
      assert(
        typed.shown && !typed.correct && !typed.unknownGuess
          && typed.history[0]?.recent.last == false)
      typed.advanceChoice(autoplay: false)
    }
    assert(typed.recallCount == [0, 3] && typed.multipleTotal == 0)
    typed.openProfile()
    assert(typed.attempts.isEmpty && !typed.logError)
    var queue = ReviewSchedule()
    queue.record(0, correct: false)
    for _ in 0..<9 { queue.record(0, correct: true) }
    assert(queue.birds[0]?.misses == 1)
    queue.record(0, correct: true)
    assert(queue.birds[0]?.recent.count == 10 && queue.birds[0]?.misses == 0)
    for _ in 0..<10 { queue.record(1, correct: false) }
    assert(queue.birds[1]?.misses == 10 && queue.priority(1) == 0)
    for i in 2...4 { queue.record(i, correct: true) }
    assert(queue.priority(1) > queue.priority(0))
    let testPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    let logURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: logURL) }
    let g = Session(prefs: testPrefs, logURL: logURL, recordings: folder, starterMedia: [:])
    g.openProfile()
    assert(g.attempts.isEmpty && !g.logError)
    g.profile = false
    g.collection.tracks = []
    assert(g.pick(flock[0], prefs: testPrefs) == nil)
    assert(flock.count == 13 && flock.allSatisfy { !$0.note.isEmpty && !$0.phrase.isEmpty })
    for (latin, entry) in ListeningGuide.entries {
      assert(!latin.isEmpty && !entry.name.isEmpty && !entry.mnemonic.isEmpty)
    }
    let oldBird = Data(
      #"{"id":1234,"name":"Robin","latin":"Turdus migratorius","phrase":"","note":"","eBirdURL":"https://ebird.org/species/amerob"}"#
        .utf8)
    let savedBird = try JSONDecoder().decode(Bird.self, from: oldBird)
    assert(savedBird.phrase == flock[1].phrase && savedBird.note == flock[1].note)
    let encodedBird = try JSONEncoder().encode(savedBird)
    let stored = try JSONSerialization.jsonObject(with: encodedBird) as! [String: Any]
    assert(stored["phrase"] == nil && stored["note"] == nil)
    let beginner = Catalog([], library: flock).parse(BeginnerSet.list)
    assert(beginner.matches.count == 13 && beginner.unknown.isEmpty)
    var library = BirdLibrary()
    let suggested = library.include(beginner.matches)
    assert(suggested.map(\.id) == flock.map(\.id) && library.additions.isEmpty)
    assert(suggested.allSatisfy { g.collection.needed(for: $0) == 3 })
    let title = BeginnerSet.name(in: library)
    library.sets.append(StudySet(name: title, members: Set(suggested.map(\.id))))
    assert(BeginnerSet.name(in: library) != title)
    let resources = try FileManager.default.contentsOfDirectory(atPath: root.path)
    assert(!resources.contains { $0.hasSuffix(".mp3") || $0.hasSuffix(".jpg") })
    if resources.contains("Starter") {
      let demoPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
      let demo = Session(prefs: demoPrefs, logURL: logURL, recordings: folder)
      assert(demo.active == Set(flock.map(\.id)))
      for bird in flock {
        let media = StarterMedia.bundled[bird.id]!
        let player = try AVAudioPlayer(contentsOf: media.audio)
        assert(
          player.duration > media.offset + 1 && NSImage(contentsOf: media.picture)?.isValid == true)
        assert(
          demo.collection.songs(for: bird) == [media.audio]
            && demo.collection.needed(for: bird) == 2)
        assert(!media.song.author.isEmpty && !media.photo.author.isEmpty)
      }
      let song = StarterMedia.bundled[0]!.audio
      demo.collection.delete(song)
      let again = CollectionModel(prefs: demoPrefs, folder: folder)
      assert(
        again.songs(for: flock[0]).isEmpty && FileManager.default.fileExists(atPath: song.path))
      print("Verified 13 offline photos, recordings, credits and persistent exclusions.")
    }
    var row: [String: Any] = [
      "id": "75501", "gen": "Cardinalis", "sp": "cardinalis", "q": "A", "type": "song",
      "rec": "Sample", "file": "https://xeno-canto.org/75501/download", "file-name": "test.mp3",
      "lic": "https://creativecommons.org/licenses/by-nc-sa/4.0/", "length": "0:40",
    ]
    assert(Candidate(row, flock[0]) != nil)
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
    for track in g.collection.tracks {
      try Data("test".utf8).write(to: track.url(in: folder))
      try JSONEncoder().encode(track).write(
        to: folder.appendingPathComponent("XC" + track.id + ".json"))
    }
    let clip = g.collection.tracks[0].url(in: folder)
    g.selected = clip
    g.tried = true
    let reviews = g.history[0]?.visits
    g.deleteCurrent()
    assert(g.selected == nil && g.total == 0 && reviews == g.history[0]?.visits)
    let reopenedClips = CollectionModel(prefs: testPrefs, folder: folder)
    assert(reopenedClips.rejected["1"] == 0 && reopenedClips.tracks.count == 2)
    assert(!FileManager.default.fileExists(atPath: clip.path))
    assert(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("XC1.json").path))
    for _ in 0..<12 { assert(g.pick(flock[0], prefs: testPrefs) != clip) }
    let clean = Candidate(row, flock[0])!
    row["id"] = "1"
    let old = Candidate(row, flock[0])!
    assert(!reopenedClips.accepts(old))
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
    let migrationPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    migrationPrefs.set(["XC2.mp3", "11.mp3"], forKey: "flaggedClips")
    let migratedClips = CollectionModel(prefs: migrationPrefs, folder: folder)
    assert(migratedClips.rejected["2"] == 0 && migratedClips.rejected["81300"] == 11)
    assert(migratedClips.tracks.map(\.id) == ["3"] && !migratedClips.deletionError)
    assert(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("XC2.mp3").path))
    assert(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("XC2.json").path))
    for u in g.collection.songs(for: flock[0]) { g.collection.delete(u) }
    assert(g.pick(flock[0], prefs: testPrefs) == nil)
    g.active = [0, 1]
    g.collection.tracks.append(
      Recording(id: "555", species: 1, author: "Sample", license: "", ext: "mp3"))
    g.start()
    assert(g.bird.id == 1)
    assert(g.collection.rejected.count == 4)
    g.collection.tracks = []
    g.active = starters
    g.start()
    g.shown = true
    g.recall(gotIt: true, autoplay: false)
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
    assert(g.mode == .recall)
    for size in 1...flock.count {
      g.active = Set(flock.prefix(size).map(\.id))
      for omit in [true, false] {
        g.start()
        g.prepareChoices(omitAnswer: omit)
        let id = g.bird.id
        assert(!g.showChoices && g.active.contains(id))
        g.hint = true
        assert(g.showChoices && g.choices.contains { $0.id == id })
        g.choose(nil)
        assert(!g.shown)
        g.setMode(.multipleChoice)
        let names = g.choices.map(\.id)
        assert(g.showChoices && names.count == 4 && Set(names).count == 4)
        assert(names.contains(id) != omit)
        if size >= 5 { assert(Set(names).isSubset(of: g.active)) }
        g.setMode(.recall)
        assert(!g.showChoices)
        g.setMode(.multipleChoice)
        assert(g.choices.map(\.id) == names && g.bird.id == id)
        g.choose(nil)
        assert(g.shown && g.correct == omit && g.total == 0)
        g.setMode(.recall)
        assert(g.correct == omit && g.shown)
        g.setMode(.multipleChoice)
        g.start()
        g.prepareChoices(omitAnswer: omit)
        g.choose(omit ? g.choices.first! : g.bird)
        assert(g.shown && g.correct != omit)
        g.setMode(.recall)
      }
    }
    g.setMode(.multipleChoice)
    assert(Session(prefs: testPrefs, recordings: folder).mode == .multipleChoice)
    g.setMode(.recall)
    let restored = Session(prefs: testPrefs, logURL: logURL, recordings: folder)
    restored.openProfile()
    assert(restored.schedule.turn == g.schedule.turn)
    let freshPrefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    freshPrefs.set(try JSONEncoder().encode([0: ["visits": 75]]), forKey: "memory")
    let migrated = Session(prefs: freshPrefs, logURL: logURL, recordings: folder)
    assert(migrated.history[0]?.visits == 75)
    for b in flock {
      let recorded = restored.attempts.filter { $0.species == b.id }.map(\.correct)
      assert((migrated.history[b.id]?.recent ?? []) == Array(recorded.suffix(10)))
    }
    let score = Score(restored.attempts)
    assert(score.total == 4 * flock.count && score.right == 2 * flock.count)
    assert(restored.attempts.filter { $0.choice == nil }.count == 2 * flock.count)
    g.start()
    g.hint = true
    g.choose(g.bird)
    g.recall(gotIt: true, autoplay: false)
    g.shown = true
    g.recall(gotIt: false, autoplay: false)
    assert(g.recallCount == [1, 1] && g.total == 2 && g.multipleTotal == 0)
    g.setMode(.multipleChoice)
    g.prepareChoices(omitAnswer: true)
    let originalTurn = g.schedule.turn
    let answered = g.bird.id
    g.choose(nil)
    g.choose(nil)
    assert(g.schedule.turn == originalTurn + 1 && g.history[answered]?.recent.last == true)
    g.advanceChoice(autoplay: false)
    g.advanceChoice(autoplay: false)
    assert(g.schedule.turn == originalTurn + 1)
    g.openProfile()
    assert(g.roundCorrect == 1 && g.total == 3 && g.multipleTotal == 1)
    assert(g.attempts.count == score.total + 1 && g.attempts.last!.correct)
    g.profile = false
    g.setMode(.recall)
    g.active = starters
    for bird in flock {
      if FileManager.default.fileExists(atPath: bird.photoURL.path) {
        assert(NSImage(contentsOf: bird.photoURL)?.isValid == true)
      }
      _ = bird.photo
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
        g.shown = true
        g.recall(gotIt: Bool.random(), autoplay: false)
      }
      assert(g.total == 10)
    }
    g.start()
    g.setMode(.multipleChoice)
    let beforeRound = g.schedule.turn
    for i in 0..<10 {
      g.prepareChoices(omitAnswer: i % 2 == 0)
      g.choose(nil)
      assert(g.shown && g.total == i)
      g.advanceChoice(autoplay: false)
    }
    assert(g.total == 10 && g.roundCorrect == 5 && g.schedule.turn == beforeRound + 10)
    let quizPrefs = UserDefaults(suiteName: "quiz." + UUID().uuidString)!
    let quiz = Session(prefs: quizPrefs, logURL: logURL, recordings: folder)
    assert(quiz.quizLength == 10)
    for length in [1, 5, 16, 100] {
      quiz.quizLength = length
      quiz.start()
      assert(quiz.total == 0 && quiz.roundLength == length)
      for number in 0..<length {
        assert(quiz.total == number)
        if number.isMultiple(of: 2) {
          quiz.setMode(.multipleChoice)
          quiz.choose(nil)
          quiz.advanceChoice(autoplay: false)
        } else {
          quiz.setMode(.recall)
          quiz.input = quiz.bird.code
          quiz.submitRecall()
          quiz.advanceChoice(autoplay: false)
        }
      }
      assert(quiz.total == length && !quiz.shown)
      assert(quiz.history.values.allSatisfy { $0.recent.count <= 10 })
    }
    assert(Session(prefs: quizPrefs, logURL: logURL, recordings: folder).quizLength == 100)
    quiz.start()
    for _ in 0..<3 {
      quiz.shown = true
      quiz.recall(gotIt: true, autoplay: false)
    }
    quiz.quizLength = 8
    quiz.finishEditing()
    assert(quiz.total == 3 && quiz.roundLength == 8)
    quiz.quizLength = 2
    quiz.finishEditing()
    assert(quiz.total == 3 && quiz.roundLength == 8)
    quiz.start()
    assert(quiz.roundLength == 2)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    let today = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!
    func attempt(_ offset: Int, _ correct: Bool) -> Attempt {
      let day = calendar.date(byAdding: .day, value: offset, to: today)!
      return Attempt(date: day, species: 0, choice: nil, correct: correct)
    }
    let days = DailyAccuracy.lastTen(
      [
        attempt(-10, true), attempt(-9, false), attempt(-2, true), attempt(0, true),
        attempt(0, false), attempt(1, true),
      ], today: today, calendar: calendar)
    assert(days.count == 10 && days[0].score.total == 1 && days[0].score.right == 0)
    assert(days[1].score.total == 0 && days[7].score.right == 1)
    assert(days[9].score.total == 2 && days[9].score.right == 1)
    assert(Set(days.map(\.id)).count == 10)
    assert(DailyAccuracy.lastTen([]).allSatisfy { $0.score.total == 0 })
    let blackbird = Taxon(
      comName: "Eurasian Blackbird", sciName: "Turdus merula", speciesCode: "eurbla",
      familyComName: "Thrushes and Allies")
    let other = Taxon(
      comName: "Superb Fairywren", sciName: "Malurus cyaneus", speciesCode: "supfai1",
      familyComName: "Fairywrens")
    let catalog = Catalog([blackbird, other], library: flock)
    let merlin = Taxon(
      comName: "Merlin", sciName: "Falco columbarius", speciesCode: "merlin",
      familyComName: "Falcons")
    let pageCatalog = Catalog([blackbird, merlin], library: flock)
    let page = """
      eBird • Bird List
      Explore
      Sign in
      November
      1. Northern CardinalCardinalis cardinalis
      3\tAmerican Robin\tTurdus migratorius\t11 Nov 2026
      Jane Merlin
      4 Black‑capped Chickadee (Poecile atricapillus)
      Eurasian Blackbird
      Turdus merula
      12 Nov 2026
      AMRO
      MODO
      Merlin Bird ID
      """
    let hotspot = """
      1. [**Northern Cardinal**](https://ebird.org/species/norcar/L166149)
      Count:14
      Date:[30 Nov 2026](https://ebird.org/checklist/S123)
      Observer:Merlin
      Location:Wood Thrush Trail
      2. [**House Finch**](https://ebird.org/species/houfin/L166149)
      """
    assert(pageCatalog.parse(hotspot).matches.map(\.id) == ["norcar", "houfin"])
    let simple = pageCatalog.parse(
      "House Finch\nCount:1\nLocation:Wood Thrush Trail\nNorthern Cardinal")
    assert(simple.unknown.isEmpty && simple.matches.map(\.id) == ["houfin", "norcar"])
    let birdsFromPage = pageCatalog.parse(page)
    assert(birdsFromPage.matches.map(\.id) == ["norcar", "amerob", "bkcchi", "eurbla"])
    assert(birdsFromPage.unknown.isEmpty)
    assert(pageCatalog.pageSpecies("Merlin\nMerlin Bird ID").map(\.id) == ["merlin"])
    let links = """
      <a href="https://ebird.org/species/amerob?yr=cur">Robin</a>
      <a href='/species/amerob'>media</a><a href="/canada/species/norcar">Cardinal</a>
      <a href="https://example.com/species/moudov">Other</a>
      """
    assert(
      pageCatalog.pageSpecies("American Robin\nWood Thrush", html: links).map(\.id) == [
        "amerob", "norcar", "woothr",
      ])
    assert(
      pageCatalog.parse("https://ebird.org/hotspot/L166149/bird-list?yr=cur&m=11").matches.isEmpty)
    print("Passed eBird plain text, formatted links, deduplication and navigation filtering.")
    let parsed = catalog.parse(
      " NOCA\r\nEurasian blackbird\nTurdus merula\n\nNot a match\n Northern Cardinal ")
    assert(parsed.matches.map(\.id) == ["norcar", "eurbla"] && parsed.unknown == ["Not a match"])
    let prefs = UserDefaults(suiteName: "test." + UUID().uuidString)!
    let sets = Session(prefs: prefs, logURL: typedLog, recordings: folder)
    let first = sets.saveSet(name: "Mixed", taxa: parsed.matches, editing: nil)
    let mixed = sets.currentSet!
    assert(first.first?.id == 0 && sets.active.count == 2)
    let second = sets.saveSet(name: "World", taxa: [blackbird, other], editing: nil)
    let unlisted = Taxon(
      comName: "Test bird", sciName: "Testus example", speciesCode: "example",
      familyComName: "Test family"
    ).bird(id: 9999)
    assert(unlisted.phrase.isEmpty && unlisted.note.isEmpty)
    assert(second.first?.id == first.last?.id && sets.birds.count == flock.count + 2)
    let reopened = Session(prefs: prefs, logURL: typedLog, recordings: folder)
    assert(reopened.currentSet?.name == "World" && reopened.active == sets.active)
    reopened.start()
    assert(second.contains { $0.id == reopened.bird.id })
    reopened.input = second.first { $0.id != reopened.bird.id }!.name
    reopened.submitRecall()
    assert(reopened.shown && !reopened.correct)
    reopened.advanceChoice(autoplay: false)
    reopened.input = reopened.bird.name.lowercased()
    reopened.submitRecall()
    assert(reopened.shown && reopened.correct)
    reopened.study(mixed)
    assert(reopened.active == mixed.members && reopened.total == 0)
    _ = reopened.saveSet(name: "Renamed", taxa: [other], editing: mixed.id)
    assert(reopened.collection.library.sets.count == 2 && reopened.bird.latin == other.sciName)
    reopened.forgetSet(mixed.id)
    assert(reopened.currentSet == nil && reopened.birds.count == flock.count + 2)
    let scoped = reopened.collection
    scoped.tracks = []
    scoped.key = "test"
    scoped.fetch(scope: [flock[0]], provider: FakeSongs(options: [clean]))
    await scoped.task?.value
    assert(scoped.tracks.count == 1 && scoped.tracks.first?.species == 0)
    print(
      "Passed import, duplicate handling, scoped download, saved sets, shared library and international Recall."
    )
    print(
      "Passed daily accuracy, quiz length, rolling review windows, automatic scoring, profile history, recall ratings, both modes, deletion, replacement, rotation, bird selection, assets and 100 practice rounds."
    )
  }
}
