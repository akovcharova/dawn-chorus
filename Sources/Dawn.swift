import AVFoundation
import SwiftUI

@main struct Dawn: App {
  @StateObject var game = Session()
  var body: some Scene {
    Window("Dawn Chorus", id: "birdPractice") {
      Practice(game: game).preferredColorScheme(.light).onAppear {
        NSApp.setActivationPolicy(.regular)
        game.start()
        game.showImports = CommandLine.arguments.contains("--import")
        game.library =
          game.showImports || CommandLine.arguments.contains("--guide")
          || game.collection.songs(for: game.bird).isEmpty
        NSApp.activate(ignoringOtherApps: true)
      }.task { await game.loadCodes() }.onDisappear { game.stop() }
    }
    .defaultSize(width: 1496, height: 939)
    .windowResizability(.contentMinSize)
    .windowStyle(.hiddenTitleBar)
  }
}
