import SwiftUI

enum PracticeSize {
  static let target = CGSize(width: 1496, height: 967)
  static func fit(available: CGSize) -> CGSize {
    let scale = min(1, available.width / target.width, available.height / target.height)
    return CGSize(
      width: (target.width * scale).rounded(), height: (target.height * scale).rounded())
  }
}

// SwiftUI can restore the previous version's smaller frame instead of the new default.
struct PracticeWindow: NSViewRepresentable {
  final class Anchor: NSView {
    private weak var configured: NSWindow?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let window, configured !== window else { return }
      configured = window
      DispatchQueue.main.async { [weak window] in
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        window.aspectRatio = PracticeSize.target
        guard !window.styleMask.contains(.fullScreen) else { return }
        let visible = screen.visibleFrame
        let size = PracticeSize.fit(available: visible.size)
        let frame = NSRect(
          x: (visible.midX - size.width / 2).rounded(),
          y: (visible.midY - size.height / 2).rounded(), width: size.width, height: size.height)
        window.setFrame(frame, display: true)
      }
    }
  }
  func makeNSView(context: Context) -> Anchor { Anchor() }
  func updateNSView(_ nsView: Anchor, context: Context) {}
}
