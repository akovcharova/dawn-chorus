import Darwin
import SwiftUI

struct Attempt: Codable, Identifiable {
  var id = UUID()
  var date = Date()
  let species: Int
  let choice: Int?
  let correct: Bool

  func answer(in birds: [Bird]) -> String {
    birds.first { $0.id == species }?.name ?? "Unknown bird"
  }
  func picked(in birds: [Bird]) -> String {
    birds.first { $0.id == choice }?.name ?? "None of the above"
  }
}

struct GuessLog {
  static let location = songFolder.deletingLastPathComponent().appendingPathComponent(
    "Guesses.jsonl")
  let url: URL
  func append(_ attempt: Attempt) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var line = try JSONEncoder().encode(attempt)
    line.append(10)
    let fd = open(url.path, O_WRONLY | O_CREAT | O_APPEND, 0o600)
    guard fd >= 0 else { throw CocoaError(.fileWriteUnknown) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try handle.write(contentsOf: line)
    try handle.close()
  }
  func read() throws -> [Attempt] {
    let bytes: Data
    do { bytes = try Data(contentsOf: url) } catch CocoaError.fileReadNoSuchFile { return [] }
    let decoder = JSONDecoder()
    return try bytes.split(separator: 10).map { try decoder.decode(Attempt.self, from: Data($0)) }
  }
}

struct Score {
  let right: Int
  let total: Int
  var percent: String {
    total == 0
      ? "—" : (Double(right) / Double(total)).formatted(.percent.precision(.fractionLength(0)))
  }
  init(_ results: [Attempt]) {
    total = results.count
    right = results.filter(\.correct).count
  }
}

enum ProfileSection: String, CaseIterable {
  case bird = "By bird"
  case day = "By day"
  case history = "Guess history"
}

struct DailyAccuracy: Identifiable {
  let id: Date
  let score: Score
  static func lastTen(_ attempts: [Attempt], today: Date = Date(), calendar: Calendar = .current)
    -> [DailyAccuracy]
  {
    let end = calendar.startOfDay(for: today)
    let groups = Dictionary(grouping: attempts) { calendar.startOfDay(for: $0.date) }
    return (-9...0).compactMap { offset in
      guard let day = calendar.date(byAdding: .day, value: offset, to: end) else { return nil }
      return DailyAccuracy(id: day, score: Score(groups[day] ?? []))
    }
  }
}

struct AccuracyChart: View {
  let days: [DailyAccuracy]
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text("Daily accuracy").font(.headline)
        Text("Last 10 days").font(.callout).foregroundStyle(pine.opacity(0.75))
        Spacer()
        Text("—  No guesses").font(.caption)
      }
      HStack(alignment: .bottom, spacing: 4) {
        ForEach(days) { day in
          let score = day.score
          let today = day.id == days.last?.id
          let detail =
            score.total == 0
            ? "No guesses" : "\(score.right) of \(score.total) correct (\(score.percent))"
          VStack(spacing: 5) {
            Text(score.percent).font(.system(size: 11, weight: .semibold)).monospacedDigit()
              .foregroundStyle(score.total == 0 ? pine.opacity(0.5) : pine)
            ZStack(alignment: .bottom) {
              RoundedRectangle(cornerRadius: 5).fill(pine.opacity(score.total == 0 ? 0.035 : 0.09))
              if score.total > 0 {
                RoundedRectangle(cornerRadius: 5).fill(today ? rust : pine)
                  .frame(height: 66 * CGFloat(score.right) / CGFloat(score.total))
              }
            }.frame(width: 27, height: 66)
            Text(today ? "Today" : day.id.formatted(.dateTime.month(.twoDigits).day(.twoDigits)))
              .font(.system(size: 11, weight: today ? .bold : .regular)).foregroundStyle(
                today ? rust : pine)
          }.frame(maxWidth: .infinity)
            .help(day.id.formatted(date: .abbreviated, time: .omitted) + " · " + detail)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(day.id.formatted(date: .long, time: .omitted) + ", " + detail)
        }
      }
    }
  }
}

struct Profile: View {
  @ObservedObject var game: Session
  var results: [Attempt] { game.attempts }
  func metric(_ value: String, _ label: String) -> some View {
    VStack(spacing: 5) {
      Text(value).font(.system(size: 30, weight: .medium, design: .serif)).monospacedDigit()
      Text(label).font(.callout)
    }.frame(maxWidth: .infinity)
  }
  func row(_ label: String, _ attempts: [Attempt]) -> some View {
    let score = Score(attempts)
    return HStack(spacing: 12) {
      Text(label).font(.headline).frame(width: 198, alignment: .leading)
      GeometryReader { bounds in
        Capsule().fill(pine.opacity(0.1)).overlay(alignment: .leading) {
          Capsule().fill(pine).frame(
            width: bounds.size.width * CGFloat(score.right) / CGFloat(max(1, score.total)))
        }
      }.frame(height: 7).accessibilityHidden(true)
      Text("\(score.right) / \(score.total)").monospacedDigit().frame(
        width: 93, alignment: .trailing)
      Text(score.percent).bold().monospacedDigit().frame(width: 50, alignment: .trailing)
    }.padding(.vertical, 9)
  }
  var body: some View {
    let overall = Score(results)
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Image(systemName: "person.crop.circle").font(.title).foregroundStyle(rust)
        Text("Your progress").font(.system(size: 28, weight: .medium, design: .serif))
        Spacer()
        if !game.collection.library.additions.isEmpty { TaxonomyCredit() }
        Button("Done") { game.profile = false }.keyboardShortcut(.defaultAction).tint(pine)
      }
      Text("Multiple choice").font(.headline)
      HStack {
        metric(overall.percent, "Accuracy")
        Divider()
        metric("\(overall.right) / \(overall.total)", "Correct guesses")
        Divider()
        metric(String(results.reversed().prefix(while: \.correct).count), "Current streak")
      }.frame(height: 62).padding(10).background(
        pine.opacity(0.07), in: RoundedRectangle(cornerRadius: 15))
      AccuracyChart(days: DailyAccuracy.lastTen(results))
      if game.logError {
        Text("Some guesses couldn’t be saved or loaded. Your history may be incomplete.")
          .foregroundStyle(rust)
      }
      if results.isEmpty {
        Spacer()
        VStack(spacing: 14) {
          Image(systemName: "bird").font(.system(size: 42)).foregroundStyle(rust)
          Text("Your first guess starts the chart").font(.title2)
          Text("Choose an answer in Multiple choice to start tracking accuracy.")
            .multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity)
        Spacer()
      } else {
        HStack(spacing: 3) {
          ForEach(ProfileSection.allCases, id: \.self) { section in
            Button {
              game.section = section
            } label: {
              Text(section.rawValue).font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .foregroundStyle(game.section == section ? Color.white : pine)
                .background(game.section == section ? pine : Color.clear, in: Capsule())
            }.buttonStyle(.plain).accessibilityAddTraits(game.section == section ? .isSelected : [])
          }
        }.padding(3).background(pine.opacity(0.07), in: Capsule())
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 4) {
            switch game.section {
            case .bird:
              let groups = Dictionary(grouping: results, by: \.species)
              ForEach(game.birds) { bird in
                if let entries = groups[bird.id] {
                  row(bird.name, entries)
                  Divider()
                }
              }
            case .day:
              let days = Dictionary(grouping: results) { Calendar.current.startOfDay(for: $0.date) }
              ForEach(days.keys.sorted(by: >), id: \.self) { day in
                row(day.formatted(date: .abbreviated, time: .omitted), days[day] ?? [])
                Divider()
              }
            case .history:
              ForEach(results.reversed()) { item in
                HStack(spacing: 12) {
                  Image(systemName: item.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(item.correct ? pine : rust).font(.title2)
                    .accessibilityLabel(item.correct ? "Correct" : "Incorrect")
                  VStack(alignment: .leading, spacing: 4) {
                    Text(item.answer(in: game.birds)).font(.headline)
                    Text("You chose \(item.picked(in: game.birds))").font(.callout)
                  }
                  Spacer()
                  Text(item.date.formatted(date: .abbreviated, time: .shortened)).font(.caption)
                }.padding(.vertical, 6)
                Divider()
              }
            }
          }.padding(.trailing, 10)
        }.id(game.section)
      }
      Text(
        "Each multiple-choice answer counts once, including “None of the above.” Recall affects review timing only."
      ).font(.callout).foregroundStyle(pine.opacity(0.8)).fixedSize(
        horizontal: false, vertical: true)
    }.padding(24).frame(width: 610, height: 670).background(paper).foregroundStyle(pine)
      .preferredColorScheme(.light)
  }
}
