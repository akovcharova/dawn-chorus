import AVFoundation
import SwiftUI

struct DownloadPanel: View {
  @ObservedObject var collection: CollectionModel
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text("Xeno-canto  ·  \(collection.tracks.count) of \(flock.count*3) extra songs").font(
        .headline)
      Text(
        "Add three songs per bird for offline practice. Your key goes only to Xeno-canto and isn’t saved."
      ).fixedSize(horizontal: false, vertical: true)
      if collection.busy {
        HStack {
          ProgressView().controlSize(.small)
          Button("Stop download") { collection.task?.cancel() }
        }
      } else if collection.tracks.count < flock.count * 3 {
        HStack {
          SecureField("Xeno-canto API key", text: $collection.key).textFieldStyle(.roundedBorder)
          Button("Download songs") { collection.fetch() }.disabled(collection.key.isEmpty)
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
                  Text(b.name).font(.headline)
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
        "Xeno-canto  ·  \(collection.tracks.count) extra songs", isExpanded: $game.showImports
      ) {
        DownloadPanel(collection: collection)
      }.tint(pine)
    }.padding(24).frame(width: 584, height: 630).background(paper).foregroundStyle(pine)
      .preferredColorScheme(.light)
  }
}
