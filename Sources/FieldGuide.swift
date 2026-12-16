import AVFoundation
import SwiftUI

struct DownloadPanel: View {
  @ObservedObject var collection: CollectionModel
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text(
        collection.replacements > 0
          ? "Find different songs for flagged clips. Your key goes only to Xeno-canto and isn’t saved."
          : "Download songs for offline practice. Your key goes only to Xeno-canto and isn’t saved."
      )
      .fixedSize(horizontal: false, vertical: true)
      if collection.busy {
        HStack {
          ProgressView().controlSize(.small)
          Button("Stop download") { collection.task?.cancel() }
        }
      } else if collection.missing > 0 {
        HStack {
          SecureField("Xeno-canto API key", text: $collection.key).textFieldStyle(.roundedBorder)
          Button(collection.replacements > 0 ? "Find replacements" : "Download songs") {
            collection.fetch(replaceOnly: collection.replacements > 0)
          }.disabled(collection.key.isEmpty)
            .buttonStyle(.borderedProminent).tint(pine)
        }
      }
      if !collection.message.isEmpty { Text(collection.message).foregroundStyle(rust) }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(
      pine.opacity(0.06), in: RoundedRectangle(cornerRadius: 12)
    )
    .onDisappear { collection.key = "" }
  }
}

struct ExtraCredits: View {
  @ObservedObject var collection: CollectionModel
  let bird: Bird
  var body: some View {
    ForEach(collection.tracks.filter { $0.species == bird.id }) { r in
      HStack {
        Link("XC" + r.id + " · " + r.author, destination: r.source)
        if let url = URL(string: r.license) { Link("License", destination: url) }
      }.font(.caption).tint(pine)
    }
  }
}
struct Guide: View {
  @ObservedObject var game: Session
  @ObservedObject var collection: CollectionModel
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Field guide").font(.system(size: 30, weight: .medium, design: .serif))
        Spacer()
        Button("Done") { game.library = false }.keyboardShortcut(.defaultAction).tint(pine)
      }
      VStack(alignment: .leading, spacing: 9) {
        HStack(spacing: 8) {
          Text("Quiz length").font(.headline)
          Spacer()
          ForEach([5, 10, 20, 50], id: \.self) { length in
            Button {
              game.quizLength = length
            } label: {
              Text(String(length)).font(.system(size: 13, weight: .semibold))
                .frame(width: 38, height: 28)
                .foregroundStyle(game.quizLength == length ? Color.white : pine)
                .background(game.quizLength == length ? pine : pine.opacity(0.07), in: Capsule())
            }.buttonStyle(.plain).accessibilityLabel("\(length) songs")
          }
          Stepper(value: $game.quizLength, in: Session.quizRange) {
            Text("\(game.quizLength) " + (game.quizLength == 1 ? "song" : "songs"))
              .monospacedDigit().frame(width: 82, alignment: .trailing)
          }.fixedSize().help("Choose 1 to 100 songs")
        }
        if game.total >= game.roundLength || game.quizLength <= game.total {
          Text("This length applies to your next quiz.").font(.callout).foregroundStyle(rust)
        }
        Divider()
        HStack {
          Text("\(game.active.count) of \(flock.count) birds in practice").font(.headline)
          Spacer()
          Button("First five") { game.change(starters) }
          Button("All birds") { game.change(everyBird) }
        }
        if !game.upcoming.isEmpty {
          HStack(spacing: 10) {
            Button {
              game.change(game.active.union(game.upcoming.map(\.id)))
            } label: {
              Label("Add next \(game.upcoming.count)", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent).tint(pine)
            Text(game.upcoming.map(\.name).joined(separator: " and ")).font(.callout).fixedSize(
              horizontal: false, vertical: true)
          }
        }
        Text("Switch birds on or off at any time. Your ratings stay saved.").font(.callout)
      }.padding(13).background(pine.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
      ScrollView {
        VStack(spacing: 0) {
          ForEach(flock) { b in
            HStack(alignment: .top, spacing: 12) {
              b.photo.resizable().scaledToFill().frame(width: 52, height: 52)
                .clipShape(Circle())
              DisclosureGroup {
                VStack(alignment: .leading, spacing: 5) {
                  Text(b.note).fixedSize(horizontal: false, vertical: true)
                  ExtraCredits(collection: collection, bird: b)
                  Text(.init(b.credits)).font(.caption).tint(pine).fixedSize(
                    horizontal: false, vertical: true)
                }.padding(.vertical, 7)
              } label: {
                VStack(alignment: .leading, spacing: 4) {
                  HStack {
                    Text(b.name).font(.headline)
                    Text(b.code).font(.system(.callout, design: .monospaced).bold())
                      .foregroundStyle(rust)
                  }
                  let n = game.history[b.id]?.visits ?? 0
                  let clips = collection.songs(for: b).count
                  Text(
                    (n == 0 ? "New" : "\(n) review" + (n == 1 ? "" : "s"))
                      + "  ·  \(clips) recording" + (clips == 1 ? "" : "s")
                  ).font(.callout).foregroundStyle(rust)
                }.frame(maxWidth: .infinity, alignment: .leading)
              }.padding(.top, 6)
              Toggle(
                b.name,
                isOn: Binding(
                  get: { game.active.contains(b.id) },
                  set: { _ in game.change(game.active.symmetricDifference([b.id])) })
              )
              .labelsHidden().toggleStyle(.switch).tint(pine).padding(.top, 12)
              .disabled(game.active == [b.id]).help(
                game.active == [b.id] ? "Keep at least one bird on" : "Include in practice")
            }.padding(.vertical, 7).padding(.trailing, 10)
            Divider()
          }
          Text(
            "Starter media from Wikimedia Commons. Photos resized. Expand each bird for notes and credits."
          ).font(.caption).padding(.vertical, 10)
        }
      }
      DisclosureGroup(
        collection.replacements > 0
          ? "Xeno-canto  ·  Replacements needed (\(collection.replacements))"
          : "Xeno-canto  ·  \(collection.tracks.count) downloads", isExpanded: $game.showImports
      ) {
        DownloadPanel(collection: collection)
      }.tint(pine)
      if !collection.flags.isEmpty {
        DisclosureGroup("Flagged recordings  ·  \(collection.flags.count)") {
          ScrollView {
            VStack(alignment: .leading, spacing: 7) {
              Text("Restore a recording to hear it in practice again.").font(.callout)
              ForEach(flock) { b in
                ForEach(collection.excluded(for: b), id: \.self) { url in
                  HStack {
                    Text(b.name)
                    Text(url == b.audio ? "Starter" : url.deletingPathExtension().lastPathComponent)
                      .font(.caption)
                    Spacer()
                    Button("Restore") { collection.mark(url, flagged: false) }.disabled(
                      collection.busy)
                  }
                }
              }
            }.padding(10)
          }.frame(maxHeight: min(136, 48 + CGFloat(collection.flags.count) * 30))
            .background(pine.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        }.tint(pine)
      }
    }.padding(24).frame(width: 584, height: 630).background(paper).foregroundStyle(pine)
      .preferredColorScheme(.light)
  }
}
