import AVFoundation
import SwiftUI

@main struct Dawn: App {
  @StateObject var game = Session()
  var body: some Scene {
    Window("Dawn Chorus", id: "practice") {
      Practice(game: game).preferredColorScheme(.light).onAppear {
        NSApp.setActivationPolicy(.regular)
        game.start()
        game.showImports =
          CommandLine.arguments.contains("--import")
          || game.collection.songs(for: game.bird).isEmpty
        game.library = game.showImports || CommandLine.arguments.contains("--guide")
        NSApp.activate(ignoringOtherApps: true)
      }.onDisappear { game.stop() }
    }.defaultSize(width: 1120, height: 740).windowResizability(.contentMinSize).windowStyle(
      .hiddenTitleBar)
  }
}
