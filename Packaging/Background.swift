import SwiftUI

@main struct InstallerArt {
  @MainActor static func main() throws {
    let artwork = ZStack(alignment: .top) {
      paper
      Hills().frame(width: 640, height: 175).offset(y: 215)
      LinearGradient(colors: [paper, paper.opacity(0)], startPoint: .top, endPoint: .bottom)
        .frame(height: 72).offset(y: 215)
      VStack(spacing: 7) {
        Text("Dawn Chorus").font(.system(size: 32, weight: .semibold, design: .serif))
        Text("Drag Dawn Chorus to Applications to install.")
          .font(.system(size: 15))
      }.foregroundStyle(pine).padding(.top, 28)
      Image(systemName: "arrow.right").font(.system(size: 36, weight: .light))
        .foregroundStyle(rust).offset(y: 154)
    }.frame(width: 640, height: 390).clipped().environment(\.colorScheme, .light)
    let renderer = ImageRenderer(content: artwork)
    for scale in [1, 2] {
      renderer.scale = CGFloat(scale)
      let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
      let file = scale == 1 ? "install.png" : "install@2x.png"
      try image.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: ".build/" + file))
    }
  }
}
