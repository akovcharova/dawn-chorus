import AVFoundation
import SwiftUI

struct Practice: View {
  @ObservedObject var game: Session
  @ObservedObject var collection: CollectionModel
  init(game: Session) {
    self.game = game
    collection = game.collection
  }
  @FocusState private var typing: Bool
  func title(_ t: String) -> some View {
    Text(t).font(.system(size: 36, weight: .medium, design: .serif)).lineLimit(1)
      .minimumScaleFactor(0.72)
  }
  func tag(_ t: String) -> some View {
    Text(t.uppercased()).tracking(1.8).font(.system(size: 11, weight: .bold))
  }
  var controls: some View {
    VStack(spacing: 10) {
      playButton
      deleteButton
    }
  }
  @ViewBuilder var deleteButton: some View {
    if let selected = game.selected {
      let included = selected == collection.starters[game.bird.id]?.audio
      Button(role: .destructive) {
        game.deleteCurrent()
      } label: {
        Label(
          included ? "Exclude recording" : "Delete recording",
          systemImage: included ? "speaker.slash" : "trash")
      }.buttonStyle(.plain).foregroundStyle(rust).help(
        included
          ? "Skip this built-in recording in all study sets."
          : "Permanently delete this recording from all study sets and skip it in future downloads."
      )
    }
  }
  @ViewBuilder var playButton: some View {
    if game.mode == .recall && !game.shown {
      playback
    } else {
      playback.keyboardShortcut(.space, modifiers: [])
    }
  }
  var playback: some View {
    Button {
      game.play()
    } label: {
      Label(
        game.playing
          ? "Stop"
          : game.tried
            ? "Play again"
            : !game.justDeleted
              ? "Play song"
              : game.collection.songs(for: game.bird).isEmpty ? "Find songs" : "Play another",
        systemImage: game.playing ? "stop.fill" : "play.fill")
    }.buttonStyle(Key()).frame(width: 170)
  }
  var modeSwitch: some View {
    HStack(spacing: 2) {
      ForEach(PlayMode.allCases, id: \.self) { mode in
        Button {
          game.setMode(mode)
        } label: {
          Text(mode.rawValue).font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 10).padding(.vertical, 7)
            .foregroundStyle(game.mode == mode ? Color.white : pine)
            .background(game.mode == mode ? pine : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .accessibilityAddTraits(game.mode == mode ? .isSelected : [])
      }
    }.padding(3).background(pine.opacity(0.08), in: Capsule())
  }
  var picture: some View {
    GeometryReader { frame in
      if game.shown && game.total < game.roundLength {
        let photo = game.bird.photo
        ZStack {
          photo.resizable().scaledToFill()
            .frame(width: frame.size.width, height: frame.size.height)
            .clipped().blur(radius: 30).overlay(pine.opacity(0.32)).accessibilityHidden(true)
          photo.resizable().scaledToFit()
            .frame(width: frame.size.width, height: frame.size.height)
            .accessibilityLabel(game.bird.name)
        }
      } else {
        Hills().accessibilityHidden(true)
      }
    }.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
  }
  func listen(height: CGFloat) -> some View {
    VStack(spacing: 18) {
      Spacer(minLength: 0)
      title("Who’s singing?")
      playButton
        .padding(.bottom, 34)
        .overlay(alignment: .bottom) { deleteButton.frame(height: 22) }
        .padding(.bottom, min(72, max(16, (height - 500) * 0.24)))
      if game.mode == .recall && game.hint && game.active.count == 1 && !game.bird.phrase.isEmpty {
        Text(game.bird.phrase).font(.title3).foregroundStyle(rust)
      } else if game.showChoices {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
          ForEach(game.choices) { b in
            Button(b.name) {
              game.choose(b)
            }
            .buttonStyle(Key(fill: pine.opacity(0.08), ink: pine))
          }
        }
      } else {
        Text(
          game.codeStatus == .ready
            ? "Enter a four-letter code or the full bird name."
            : "Enter the full bird name. Four-letter codes are unavailable."
        ).foregroundStyle(pine.opacity(0.78))
          .font(.system(size: 15))
      }
      if game.unknownGuess {
        Text("Unknown code or name. Try again or use Hint.").foregroundStyle(rust).font(.callout)
      }
      HStack(spacing: 12) {
        if game.mode == .multipleChoice {
          Button("None of the above") { game.choose(nil) }
            .buttonStyle(Key(fill: pine.opacity(0.08), ink: pine))
        } else {
          VStack(spacing: 12) {
            TextField("Code or full name", text: $game.input)
              .textFieldStyle(.plain).font(.system(size: 16))
              .focused($typing).autocorrectionDisabled()
              .onSubmit { game.submitRecall() }
              .onAppear { typing = true }
              .padding(.horizontal, 14).frame(height: 46)
              .background(.white, in: RoundedRectangle(cornerRadius: 13))
              .overlay(
                RoundedRectangle(cornerRadius: 13).stroke(
                  game.unknownGuess ? rust : pine.opacity(typing ? 0.65 : 0.24)))
            HStack(spacing: 12) {
              Button {
                game.hint.toggle()
              } label: {
                Label(game.hint ? "Hide hint" : "Hint", systemImage: "lightbulb")
              }.buttonStyle(Key(fill: pine.opacity(0.09), ink: pine))
              Button("Check") {
                game.submitRecall()
                typing = !game.shown
              }
              .buttonStyle(Key(fill: rust))
            }
          }
        }
      }
      Spacer(minLength: 0)
    }
  }
  func feedback(_ guess: String, compact: Bool) -> some View {
    let color =
      game.correct
      ? Color(red: 0.06, green: 0.38, blue: 0.26) : Color(red: 0.70, green: 0.19, blue: 0.10)
    return VStack(spacing: 7) {
      HStack(spacing: 9) {
        Image(systemName: game.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
          .font(.system(size: compact ? 23 : 29, weight: .semibold))
          .accessibilityHidden(true)
        Text(game.correct ? "Correct!" : "Incorrect")
          .font(.system(size: compact ? 24 : 30, weight: .bold, design: .rounded))
      }
      .padding(.horizontal, compact ? 15 : 20)
      .padding(.vertical, compact ? 7 : 10)
      .background(color.opacity(0.10), in: Capsule())
      if !game.correct {
        Text("You guessed \(guess)").font(.system(size: compact ? 14 : 17, weight: .medium))
          .fixedSize(horizontal: false, vertical: true)
      }
    }.foregroundStyle(color)
      .accessibilityElement(children: .combine)
  }
  func answer(compact: Bool) -> some View {
    VStack(spacing: compact ? 8 : 20) {
      Spacer(minLength: 0)
      if let guess = game.guess { feedback(guess, compact: compact) }
      HStack(spacing: 5) {
        title(game.bird.name)
        Link(destination: game.bird.eBirdURL) {
          Image(systemName: "info.circle").font(.system(size: 18, weight: .medium))
            .foregroundStyle(pine).frame(width: 28, height: 28).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("View \(game.bird.name) on eBird")
        .accessibilityLabel("View \(game.bird.name) on eBird")
      }
      HStack {
        Text(game.bird.code).font(.system(.body, design: .monospaced).bold()).foregroundStyle(rust)
        Text(game.bird.latin).italic()
      }
      if !game.bird.phrase.isEmpty {
        Divider()
        Text("“\(game.bird.phrase)”").font(.system(size: 23, weight: .medium, design: .serif))
          .foregroundStyle(rust)
        if !game.bird.note.isEmpty {
          Text(game.bird.note).font(.system(size: 16)).lineSpacing(3).fixedSize(
            horizontal: false, vertical: true)
        }
      }
      controls
      Spacer(minLength: 0)
      if game.answeredInChoice || game.typedAnswer {
        Button("Next") { game.advanceChoice() }.buttonStyle(Key()).keyboardShortcut(
          .return, modifiers: [])
      } else {
        tag("Did you recognize it?")
        HStack {
          Button("Got it") { game.recall(gotIt: true) }.buttonStyle(Key())
          Button("Missed") { game.recall(gotIt: false) }.buttonStyle(Key(fill: rust))
        }
      }
    }.multilineTextAlignment(.center)
  }
  var summary: some View {
    VStack(alignment: .leading, spacing: 22) {
      Spacer(minLength: 0)
      title("Quiz complete")
      if game.multipleTotal > 0 {
        tag("Multiple choice")
        title("\(game.roundCorrect) of \(game.multipleTotal) correct")
      }
      if game.recallCount.reduce(0, +) > 0 {
        tag("Recall")
        title("\(game.recallCount[0]) got it   ·   \(game.recallCount[1]) missed")
      }
      Spacer()
      Button("Another round") {
        game.start()
        game.play()
      }.buttonStyle(Key())
    }
  }
  var body: some View {
    VStack(spacing: 24) {
      HStack(spacing: 14) {
        Image(systemName: "sun.horizon.fill").font(.title).foregroundStyle(rust)
        Text("Dawn Chorus").font(.system(size: 23, weight: .semibold, design: .serif))
        Spacer()
        modeSwitch.disabled(game.shown).help("Choose a mode before answering")
        Spacer()
        if !game.collection.library.additions.isEmpty { TaxonomyCredit() }
        Button {
          game.stop()
          game.library = true
        } label: {
          Label("Field guide", systemImage: "book")
        }.buttonStyle(.plain)
        Button {
          game.openProfile()
        } label: {
          Image(systemName: "person.crop.circle").font(.system(size: 23)).frame(
            width: 32, height: 32)
        }.buttonStyle(.plain).help("Your progress").accessibilityLabel("Your progress")
      }
      GeometryReader { area in
        let gap: CGFloat = area.size.width < 940 ? 26 : 38
        let panelWidth = min(620, max(425, (area.size.width - gap) * 0.46))
        HStack(spacing: gap) {
          picture.frame(width: area.size.width - gap - panelWidth)
          VStack(spacing: 16) {
            HStack {
              Button {
                game.stop()
                game.library = true
              } label: {
                HStack(spacing: 5) {
                  tag(
                    "\(game.currentSet?.name ?? "Practice")   /   \(game.active.count) "
                      + (game.active.count == 1 ? "bird" : "birds")
                  )
                  .lineLimit(1)
                  Image(systemName: "slider.horizontal.3").foregroundStyle(rust)
                }
              }.buttonStyle(.plain).help("Choose practice birds")
              Spacer()
              tag("Song \(min(game.roundLength,game.total+1)) of \(game.roundLength)")
            }
            HStack(spacing: game.roundLength > 40 ? 1 : game.roundLength > 20 ? 3 : 5) {
              ForEach(0..<game.roundLength, id: \.self) { i in
                Capsule().fill(i < game.total ? pine : i == game.total ? rust : pine.opacity(0.13))
                  .frame(
                    height: 4)
              }
            }
            if game.total >= game.roundLength {
              summary
            } else if !game.shown && game.collection.songs(for: game.bird).isEmpty
              && !game.justDeleted
            {
              Spacer()
              Text("No songs ready").font(.title)
              Text("Download songs or choose another set in the Field guide.")
                .multilineTextAlignment(.center)
              Button("Field guide") { game.library = true }.buttonStyle(Key()).frame(width: 190)
              Spacer()
            } else if game.shown {
              answer(compact: area.size.height < 620)
            } else {
              listen(height: area.size.height)
            }
          }.frame(width: panelWidth, height: area.size.height)
        }
      }
    }.padding(30).frame(minWidth: 920, minHeight: 640).background(paper).foregroundStyle(pine)
      .alert("Couldn’t remove every recording file", isPresented: $collection.deletionError) {
        Button("OK") {}
      } message: {
        Text(
          "Deleted clips are excluded from practice. Dawn Chorus will retry file cleanup next time it opens."
        )
      }
      .sheet(isPresented: $game.profile) { Profile(game: game) }
      .sheet(isPresented: $game.library, onDismiss: { game.finishEditing() }) {
        Guide(game: game, collection: game.collection)
      }.alert("Couldn’t play this recording", isPresented: $game.error) { Button("OK") {} }
  }
}
