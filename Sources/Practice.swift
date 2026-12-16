import AVFoundation
import SwiftUI

struct Practice: View {
  @ObservedObject var game: Session
  @FocusState private var typing: Bool
  func title(_ t: String) -> some View {
    Text(t).font(.system(size: 32, weight: .medium, design: .serif))
  }
  func tag(_ t: String) -> some View {
    Text(t.uppercased()).tracking(1.8).font(.system(size: 11, weight: .bold))
  }
  var controls: some View {
    ZStack {
      playButton
      HStack {
        Spacer().frame(width: 379)
        if game.justFlagged != nil {
          Button {
            game.undoFlag()
          } label: {
            Label("Undo flag", systemImage: "arrow.uturn.backward")
          }.buttonStyle(.plain).foregroundStyle(rust).help("Restore the recording you just flagged")
        } else if game.selected != nil {
          Button {
            game.flagCurrent()
          } label: {
            Label("Flag for replacement", systemImage: "flag")
          }.buttonStyle(.plain).foregroundStyle(rust).help(
            "Stop and exclude just this recording. Find replacements in Field guide.")
        }
        Spacer(minLength: 0)
      }.frame(width: 570)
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
            : game.justFlagged == nil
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
  var listen: some View {
    VStack(spacing: 18) {
      Hills().frame(height: game.mode == .recall && game.hint ? 160 : 202).clipShape(
        RoundedRectangle(cornerRadius: 22))
      title("Who’s singing?")
      controls
      if game.mode == .recall && game.hint && game.active.count == 1 {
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
        Text("Enter a four-letter code or the full bird name.").foregroundStyle(pine.opacity(0.78))
          .font(.system(size: 15))
      }
      Spacer(minLength: 0)
      if game.unknownGuess {
        Text("Unknown code or name. Try again or use Hint.").foregroundStyle(rust).font(.callout)
      }
      HStack(spacing: 12) {
        if game.mode == .multipleChoice {
          Button("None of the above") { game.choose(nil) }
            .buttonStyle(Key(fill: pine.opacity(0.08), ink: pine))
        } else {
          Button {
            game.hint.toggle()
          } label: {
            Label(game.hint ? "Hide" : "Hint", systemImage: "lightbulb")
          }.buttonStyle(Key(fill: pine.opacity(0.09), ink: pine)).frame(width: 105)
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
          Button("Check") {
            game.submitRecall()
            typing = !game.shown
          }
          .buttonStyle(Key(fill: rust)).frame(width: 102)
        }
      }
    }
  }
  var answer: some View {
    VStack(spacing: 8) {
      ZStack {
        game.bird.photo.resizable().scaledToFill().frame(width: 570, height: 224)
          .blur(radius: 20).overlay(pine.opacity(0.4))
        game.bird.photo.resizable().scaledToFit().frame(height: 224)
      }.frame(width: 570, height: 224).clipShape(RoundedRectangle(cornerRadius: 22))
      if let guess = game.guess {
        Text(game.correct ? "Correct!" : "Incorrect · You guessed \(guess)").font(.headline)
          .foregroundStyle(rust)
      }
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
      Text("“\(game.bird.phrase)”").font(.system(size: 20, weight: .medium, design: .serif))
        .foregroundStyle(rust)
      Text(
        game.selected != nil && game.selected != game.bird.audio
          ? game.bird.note.components(separatedBy: " A chickadee sings")[0].components(
            separatedBy: " Other birds sing")[0] : game.bird.note
      ).font(.system(size: 15)).multilineTextAlignment(.center).frame(maxWidth: 510).fixedSize(
        horizontal: false, vertical: true)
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
    }
  }
  var summary: some View {
    VStack(spacing: 25) {
      Hills().frame(height: 200).clipShape(RoundedRectangle(cornerRadius: 22))
      title("Ten songs, one round")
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
    VStack(spacing: 18) {
      HStack {
        Image(systemName: "sun.horizon.fill").font(.title).foregroundStyle(rust)
        Text("Dawn Chorus").font(.system(size: 23, weight: .semibold, design: .serif))
        Spacer()
        modeSwitch.disabled(game.shown).help("Choose a mode before answering")
        Spacer()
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
      HStack {
        Button {
          game.stop()
          game.library = true
        } label: {
          HStack(spacing: 5) {
            tag(
              "Eastern US   /   \(game.active.count) " + (game.active.count == 1 ? "bird" : "birds")
            )
            Image(systemName: "slider.horizontal.3").foregroundStyle(rust)
          }
        }.buttonStyle(.plain).help("Choose practice birds")
        Spacer()
        tag("Song \(min(10,game.total+1)) of 10")
      }
      HStack(spacing: 5) {
        ForEach(0..<10) { i in
          Capsule().fill(i < game.total ? pine : i == game.total ? rust : pine.opacity(0.13)).frame(
            height: 4)
        }
      }
      if game.total == 10 { summary } else if game.shown { answer } else { listen }
    }.padding(30).frame(width: 630, height: 700).background(paper).foregroundStyle(pine)
      .sheet(isPresented: $game.profile) { Profile(game: game) }
      .sheet(isPresented: $game.library, onDismiss: { game.finishEditing() }) {
        Guide(game: game, collection: game.collection)
      }.alert("Couldn’t play this recording", isPresented: $game.error) { Button("OK") {} }
  }
}
