import AVFoundation
import SwiftUI

struct Memory: Codable {
  var due = Date.distantPast
  var interval = 0.0
  var visits = 0
  mutating func rate(_ grade: Int) {
    visits += 1
    interval =
      grade == 2 ? 600 : grade == 1 ? max(86400, interval * 1.5) : max(259200, interval * 2.5)
    due = Date().addingTimeInterval(interval)
  }
}
let starters = Set(flock.prefix(5).map(\.id))
let everyBird = Set(flock.map(\.id))
func loadBirds(_ prefs: UserDefaults = .standard) -> Set<Int> {
  let available = Set(prefs.array(forKey: "practiceBirds") as? [Int] ?? []).intersection(everyBird)
  return available.isEmpty ? starters : available
}
@MainActor final class Session: ObservableObject {
  @Published var history =
    (try? JSONDecoder().decode(
      [Int: Memory].self, from: UserDefaults.standard.data(forKey: "memory") ?? Data())) ?? [:]
  @Published var choices: [Bird] = []
  @Published var bird = flock[0]
  @Published var hint = false
  @Published var shown = false
  @Published var playing = false
  @Published var tried = false
  @Published var count = [0, 0, 0]
  @Published var guess: String?
  @Published var showImports = false
  @Published var active = loadBirds()
  var upcoming: [Bird] { Array(flock.filter { !active.contains($0.id) }.prefix(2)) }
  var before: Set<Int>?
  func change(_ birds: Set<Int>, prefs: UserDefaults = .standard) {
    guard !birds.isEmpty, birds.isSubset(of: everyBird), birds != active else { return }
    if before == nil { before = active }
    active = birds
    prefs.set(birds.sorted(), forKey: "practiceBirds")
  }
  func finishEditing() {
    if let justFlagged, !collection.flagged(justFlagged) { self.justFlagged = nil }
    guard let original = before else { return }
    before = nil
    guard original != active else { return }
    let added = active.subtracting(original)
    if total == 10 {
      start()
      return
    }
    if !added.isEmpty || !active.contains(bird.id) {
      if !ids.isEmpty { ids.removeLast() }
      next(prefer: added)
    } else {
      choices = options(for: bird)
    }
  }
  func options(for current: Bird) -> [Bird] {
    let others = flock.filter { active.contains($0.id) && $0.id != current.id }
    return ([current] + Array(others.shuffled().prefix(3))).shuffled()
  }
  @Published var library = false
  @Published var error = false
  var total: Int { count.reduce(0, +) }
  let collection: CollectionModel
  init(prefs: UserDefaults = .standard) {
    collection = CollectionModel(prefs: prefs)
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
  var ids: [Int] = []
  var retry: [Int: Int] = [:]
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
    ids = []
    retry = [:]
    count = [0, 0, 0]
    next()
  }
  func next(prefer: Set<Int> = []) {
    stop()
    selected = nil
    justFlagged = nil
    shown = false
    hint = false
    tried = false
    guess = nil
    guard total < 10 else { return }
    let group = flock.filter { active.contains($0.id) }
    let playable = group.filter { !collection.songs(for: $0).isEmpty }
    let pool = playable.isEmpty ? group : playable
    let candidates = pool.shuffled().filter { !ids.suffix(min(2, pool.count - 1)).contains($0.id) }
    func score(_ b: Bird) -> Double {
      if let r = retry[b.id], r <= total { return -1e12 }
      let due = history[b.id]?.due.timeIntervalSinceNow ?? -1e10
      return due
    }
    bird =
      pool.filter { prefer.contains($0.id) }.randomElement() ?? candidates.min {
        score($0) < score($1)
      }!
    ids.append(bird.id)
    choices = options(for: bird)
  }
  func rate(_ grade: Int, save: Bool = true) {
    history[bird.id, default: Memory()].rate(grade)
    if save { UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: "memory") }
    retry[bird.id] = grade == 2 ? total + 3 : nil
    count[grade] += 1
    next()
    if save && total < 10 { play() }
  }
}
