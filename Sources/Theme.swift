import AVFoundation
import SwiftUI

let pine = Color(red: 0.07, green: 0.23, blue: 0.21)
let paper = Color(red: 0.986, green: 0.974, blue: 0.935)
let rust = Color(red: 0.64, green: 0.27, blue: 0.13)
struct Hills: View {
  var body: some View {
    Canvas { c, s in
      let w = s.width
      let h = s.height
      c.fill(
        Path(CGRect(origin: .zero, size: s)),
        with: .linearGradient(
          Gradient(colors: [
            Color(red: 0.77, green: 0.86, blue: 0.84), Color(red: 1, green: 0.87, blue: 0.66),
            Color.orange,
          ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
      let r = h * 0.22
      c.fill(
        Path(ellipseIn: CGRect(x: w * 0.5 - r, y: h * 0.45 - r, width: r * 2, height: r * 2)),
        with: .color(Color(red: 1, green: 0.97, blue: 0.78)))
      for k in 0..<4 {
        let a = Double(k)
        let color = [
          Color(red: 0.62, green: 0.69, blue: 0.60), Color(red: 0.38, green: 0.56, blue: 0.52),
          Color(red: 0.19, green: 0.39, blue: 0.36), pine,
        ][k]
        var trees = Path()
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h))
        for i in 0...400 {
          let x = Double(i) / 400
          let base = 0.51 + a * 0.128 + 0.066 * sin(10 * x + 4 * a) + 0.026 * sin(23 * x + a * 6)
          let y = h * (base - 0.34 * abs(x - 0.5) + 0.009 * sin(187 * x))
          path.addLine(to: CGPoint(x: x * w, y: y))
          if k > 0 && i % 2 == 0 {
            let t = (0.03 + 0.05 * abs(sin(Double(i) * 33.1))) * Double(k) * h * abs(x - 0.5)
            for j in 0...2 {
              let b = Double(j)
              let yy = y - t + b * t * 0.29
              let dx = t * (0.09 + b * 0.04)
              trees.move(to: CGPoint(x: x * w - dx, y: yy + t * 0.52))
              trees.addLine(to: CGPoint(x: x * w, y: yy))
              trees.addLine(to: CGPoint(x: x * w + dx, y: yy + t * 0.52))
              trees.closeSubpath()
            }
          }
        }
        path.addLine(to: CGPoint(x: w, y: h))
        path.addLine(to: CGPoint(x: 0, y: h))
        c.fill(trees, with: .color(color))
        c.fill(path, with: .color(color))
      }
      for (x, y, d) in [(0.68, 0.31, 14.0), (0.75, 0.21, 9.0), (0.79, 0.35, 6.0)] {
        var p = Path()
        let a = w * x
        let b = h * y
        p.move(to: CGPoint(x: a - d, y: b - d * 0.4))
        p.addQuadCurve(
          to: CGPoint(x: a, y: b + d * 0.18), control: CGPoint(x: a - d * 0.3, y: b - d * 0.44))
        p.addQuadCurve(
          to: CGPoint(x: a + d, y: b - d * 0.6), control: CGPoint(x: a + d * 0.3, y: b - d * 0.6))
        c.stroke(p, with: .color(pine), lineWidth: 1.8)
      }
    }
  }
}
struct Key: ButtonStyle {
  var fill: Color = pine
  var ink: Color = .white
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
      .frame(maxWidth: .infinity, minHeight: 46).background(
        fill, in: RoundedRectangle(cornerRadius: 13)
      )
      .opacity(configuration.isPressed ? 0.6 : 1)
  }
}

// Use the property wrapper with Command Line Tools SDKs that lack SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

struct TaxonomyCredit: View {
  var body: some View {
    Link("Taxonomy · eBird.org", destination: URL(string: "https://ebird.org/")!)
      .font(.caption).foregroundStyle(pine.opacity(0.8)).buttonStyle(.plain)
  }
}

struct DownloadWarning: View {
  let songs: Int
  var body: some View {
    if songs >= 50 {
      Text(
        "Large download (up to \(songs) songs). Please choose smaller groups to reduce load on Xeno-canto."
      )
      .font(.callout).foregroundStyle(rust).fixedSize(horizontal: false, vertical: true)
    }
  }
}
