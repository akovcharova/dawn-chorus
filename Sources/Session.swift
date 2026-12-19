import AVFoundation
import SwiftUI

enum PlayMode: String, CaseIterable {
  case recall = "Recall"
  case multipleChoice = "Multiple choice"
}

struct Memory: Codable {
  var visits = 0
  private(set) var recent: [Bool] = []
  private(set) var lastTurn = 0
  var misses: Int { recent.filter { !$0 }.count }
  mutating func record(correct: Bool, turn: Int) {
    visits += 1
    recent = Array((recent + [correct]).suffix(10))
    lastTurn = turn
  }
}

struct ReviewSchedule: Codable {
  var turn = 0
  var birds: [Int: Memory] = [:]

  mutating func record(_ id: Int, correct: Bool) {
    turn += 1
    birds[id, default: Memory()].record(correct: correct, turn: turn)
  }

  // Weight elapsed questions by the number of misses in each bird's own window.
  // A bird with no misses still gains priority as it waits.
  func priority(_ id: Int) -> Int {
    guard let memory = birds[id], !memory.recent.isEmpty else { return Int.max }
    return (turn - memory.lastTurn) * (2 + memory.misses)
  }

  static func load(_ prefs: UserDefaults, log: GuessLog) throws -> Self {
    let decoder = JSONDecoder()
    if let data = prefs.data(forKey: "reviewSchedule") {
      return try decoder.decode(Self.self, from: data)
    }
    var schedule = Self()
    for answer in try log.read() { schedule.record(answer.species, correct: answer.correct) }
    // Earlier difficulty ratings don't indicate correctness. Keep only their review counts.
    struct Legacy: Decodable { let visits: Int }
    if let data = prefs.data(forKey: "memory"),
      let old = try? decoder.decode([Int: Legacy].self, from: data)
    {
      for (id, record) in old {
        let visits = max(record.visits, schedule.birds[id]?.visits ?? 0)
        schedule.birds[id, default: Memory()].visits = visits
      }
    }
    return schedule
  }
}
let starters = Set(flock.prefix(5).map(\.id))
func loadBirds(_ prefs: UserDefaults = .standard, birds: [Bird] = flock) -> Set<Int> {
  let available = Set(prefs.array(forKey: "practiceBirds") as? [Int] ?? []).intersection(
    birds.map(\.id))
  return available.isEmpty ? starters : available
}
@MainActor final class Session: ObservableObject {
  enum CodeStatus { case idle, loading, ready, unavailable }
  @Published private(set) var codeStatus = CodeStatus.idle
  func loadCodes() async {
    guard codeStatus == .idle || codeStatus == .unavailable else { return }
    codeStatus = .loading
    do {
      BirdNames.install(try await AlphaCodes.load())
      codeStatus = .ready
    } catch { codeStatus = .unavailable }
  }
  @Published private(set) var schedule = ReviewSchedule()
  var history: [Int: Memory] { schedule.birds }
  private let log: GuessLog
  @Published var profile = false
  @Published var section = ProfileSection.bird
  @Published private(set) var attempts: [Attempt] = []
  @Published private(set) var logError = false
  @Published private(set) var recallCount = [0, 0]
  @Published private(set) var roundCorrect = 0
  @Published private(set) var multipleTotal = 0
  func openProfile() {
    stop()
    do { attempts = try log.read() } catch { logError = true }
    profile = true
  }
  private let preferences: UserDefaults
  @Published private(set) var mode: PlayMode
  @Published private var recallChoices: [Bird] = []
  @Published private var multipleChoices: [Bird] = []
  var choices: [Bird] { mode == .recall ? recallChoices : multipleChoices }
  var showChoices: Bool { mode == .multipleChoice || hint }
  @Published private(set) var correct = false

  @Published var input = "" {
    didSet { if input != oldValue { unknownGuess = false } }
  }
  @Published private(set) var unknownGuess = false
  private(set) var typedAnswer = false

  func submitRecall() {
    guard mode == .recall, !shown, total < roundLength else { return }
    let resolved = BirdNames.resolve(input)
    let name = BirdNames.normalized(resolved?.name ?? input)
    let match = birds.first {
      BirdNames.normalized($0.name) == name || BirdNames.normalized($0.latin) == name
    }
    guard let answer = match?.name ?? resolved?.name else {
      unknownGuess = true
      return
    }
    unknownGuess = false
    typedAnswer = true
    guess = answer
    correct = match?.id == bird.id
    recordResult(correct)
    shown = true
  }

  func setMode(_ newMode: PlayMode) {
    guard mode != newMode else { return }
    hint = false
    input = ""
    unknownGuess = false
    mode = newMode
    preferences.set(newMode.rawValue, forKey: "playMode")
  }

  // Keep both lists stable when switching modes or replaying the same question.
  func prepareChoices(omitAnswer: Bool = Int.random(in: 0..<5) == 0) {
    let others = birds.filter { active.contains($0.id) && $0.id != bird.id }.shuffled()
    recallChoices = ([bird] + others.prefix(3)).shuffled()
    let outsideGroup = birds.filter { !active.contains($0.id) && $0.id != bird.id }.shuffled()
    let candidates = others + outsideGroup
    multipleChoices = ((omitAnswer ? [] : [bird]) + candidates.prefix(omitAnswer ? 4 : 3))
      .shuffled()
  }

  func choose(_ choice: Bird?) {
    guard !shown, showChoices, total < roundLength else { return }
    if let choice {
      guard choices.contains(where: { $0.id == choice.id }) else { return }
      guess = choice.name
      correct = choice.id == bird.id
    } else {
      guard mode == .multipleChoice else { return }
      guess = "None of the above"
      correct = !choices.contains(where: { $0.id == bird.id })
    }
    answeredInChoice = mode == .multipleChoice
    if answeredInChoice {
      recordResult(correct)
      let entry = Attempt(species: bird.id, choice: choice?.id, correct: correct)
      do { try log.append(entry) } catch { logError = true }
    }
    shown = true
  }
  @Published var bird = flock[0]
  @Published var hint = false
  @Published var shown = false
  private(set) var answeredInChoice = false
  @Published var playing = false
  @Published var tried = false
  @Published var guess: String?
  @Published var showImports = false
  @Published var active: Set<Int>
  var birds: [Bird] { collection.birds }
  var currentSet: StudySet? {
    collection.library.sets.first { $0.id == collection.library.selected }
  }
  func study(_ set: StudySet) {
    collection.library.selected = set.id
    active = set.members
    preferences.set(active.sorted(), forKey: "practiceBirds")
    before = nil
    start()
  }
  func saveSet(name: String, taxa: [Taxon], editing: UUID?) -> [Bird] {
    var library = collection.library
    let selected = library.include(taxa)
    let set = StudySet(id: editing ?? UUID(), name: name, members: Set(selected.map(\.id)))
    if let index = library.sets.firstIndex(where: { $0.id == set.id }) {
      library.sets[index] = set
    } else {
      library.sets.append(set)
    }
    collection.library = library
    study(set)
    return selected
  }
  func forgetSet(_ id: UUID) {
    collection.library.sets.removeAll { $0.id == id }
    if collection.library.selected == id { collection.library.selected = nil }
    objectWillChange.send()
  }
  var upcoming: [Bird] { Array(birds.filter { !active.contains($0.id) }.prefix(2)) }
  var before: Set<Int>?
  func change(_ birds: Set<Int>, prefs: UserDefaults = .standard) {
    guard !birds.isEmpty, birds.isSubset(of: self.birds.map(\.id)), birds != active else { return }
    if before == nil { before = active }
    collection.library.selected = nil
    active = birds
    prefs.set(birds.sorted(), forKey: "practiceBirds")
  }
  static let quizRange = 1...100
  @Published private(set) var roundLength = 10
  @Published var quizLength = 10 {
    didSet { preferences.set(quizLength, forKey: "quizLength") }
  }
  func finishEditing() {
    // A shorter setting must never discard completed answers or reopen a finished round.
    if total < roundLength && quizLength > total { roundLength = quizLength }
    if let justFlagged, !collection.flagged(justFlagged) { self.justFlagged = nil }
    if !shown && justFlagged == nil && collection.songs(for: bird).isEmpty && before == nil {
      next()
    }
    guard let original = before else { return }
    before = nil
    guard original != active else { return }
    let added = active.subtracting(original)
    if total >= roundLength {
      start()
      return
    }
    if answeredInChoice || typedAnswer {
      // A submitted answer belongs to the current round even when the group changes.
      if !added.isEmpty || !active.contains(bird.id) {
        advanceChoice(autoplay: false, prefer: added)
      }
      return
    }
    if !added.isEmpty || !active.contains(bird.id) {
      next(prefer: added)
    } else {
      prepareChoices()
    }
  }
  @Published var library = false
  @Published var error = false
  var total: Int { multipleTotal + recallCount.reduce(0, +) }
  let collection: CollectionModel
  init(prefs: UserDefaults = .standard, logURL: URL = GuessLog.location) {
    log = GuessLog(url: logURL)
    preferences = prefs
    let length = prefs.integer(forKey: "quizLength")
    if Self.quizRange.contains(length) {
      quizLength = length
      roundLength = length
    }
    mode = PlayMode(rawValue: prefs.string(forKey: "playMode") ?? "") ?? .recall
    collection = CollectionModel(prefs: prefs)
    active = loadBirds(prefs, birds: collection.birds)
    do { schedule = try ReviewSchedule.load(prefs, log: log) } catch { logError = true }
  }
  @Published var selected: URL?
  @Published var justFlagged: URL?
  func flagCurrent() {
    guard let clip = selected else { return }
    stop()
    collection.mark(clip, flagged: true)
    justFlagged = clip
    selected = nil
    tried = false
    showImports = true
  }
  func undoFlag() {
    guard let clip = justFlagged else { return }
    collection.mark(clip, flagged: false)
    selected = clip
    tried = true
    justFlagged = nil
  }
  func pick(_ bird: Bird, prefs: UserDefaults = .standard) -> URL? {
    let all = collection.songs(for: bird)
    if all.count <= 1 { return all.first }
    let key = "played-\(bird.id)"
    let used = prefs.stringArray(forKey: key) ?? []
    var pool = all.filter { !used.contains($0.lastPathComponent) }
    var order = used
    if pool.isEmpty {
      pool = all.filter { $0.lastPathComponent != used.last }
      order = []
    }
    let picked = pool.randomElement() ?? all[0]
    prefs.set(order + [picked.lastPathComponent], forKey: key)
    return picked
  }
  var player: AVAudioPlayer?
  var timer: Timer?
  var token = UUID()
  func stop() {
    timer?.invalidate()
    player?.stop()
    playing = false
  }
  func play() {
    if playing {
      stop()
      return
    }
    do {
      if selected == nil { selected = pick(bird) }
      guard let selected else {
        showImports = true
        library = true
        return
      }
      justFlagged = nil
      let extra = selected != bird.audio
      let p = try AVAudioPlayer(contentsOf: selected)
      player = p
      let offset: Double = extra ? 0 : [1: 4.7, 9: 2.5, 11: 0.8][bird.id] ?? 0
      p.currentTime = offset
      let volumes: [Int: Float] = [
        0: 0.44, 1: 0.72, 3: 0.48, 4: 0.68, 5: 0.27, 7: 0.37, 9: 0.46, 11: 0.46, 12: 0.65,
      ]
      p.volume = extra ? 0.65 : volumes[bird.id] ?? 1
      guard p.play() else {
        error = true
        return
      }
      playing = true
      tried = true
      let current = UUID()
      token = current
      timer = Timer.scheduledTimer(withTimeInterval: min(12, p.duration - offset), repeats: false) {
        [weak self] _ in
        Task { @MainActor in if self?.token == current { self?.stop() } }
      }
    } catch { self.error = true }
  }
  func start() {
    roundLength = quizLength
    multipleTotal = 0
    recallCount = [0, 0]
    roundCorrect = 0
    next()
  }
  func next(prefer: Set<Int> = []) {
    stop()
    selected = nil
    justFlagged = nil
    shown = false
    answeredInChoice = false
    typedAnswer = false
    input = ""
    unknownGuess = false
    hint = false
    tried = false
    guess = nil
    correct = false
    guard total < roundLength else { return }
    let group = birds.filter { active.contains($0.id) }
    let playable = group.filter { !collection.songs(for: $0).isEmpty }
    let pool = playable.isEmpty ? group : playable
    bird =
      pool.filter { prefer.contains($0.id) }.randomElement()
      ?? pool.shuffled().max { schedule.priority($0.id) < schedule.priority($1.id) }!
    prepareChoices()
  }

  private func recordResult(_ correct: Bool) {
    schedule.record(bird.id, correct: correct)
    do { preferences.set(try JSONEncoder().encode(schedule), forKey: "reviewSchedule") } catch {
      logError = true
    }
  }

  func advanceChoice(autoplay: Bool = true, prefer: Set<Int> = []) {
    guard shown, answeredInChoice || typedAnswer, total < roundLength else { return }
    if typedAnswer {
      recallCount[correct ? 0 : 1] += 1
    } else {
      multipleTotal += 1
      if correct { roundCorrect += 1 }
    }
    next(prefer: prefer)
    if autoplay && total < roundLength { play() }
  }

  func recall(gotIt: Bool, autoplay: Bool = true) {
    guard shown, !answeredInChoice, !typedAnswer, total < roundLength else { return }
    recordResult(gotIt)
    recallCount[gotIt ? 0 : 1] += 1
    next()
    if autoplay && total < roundLength { play() }
  }
}
