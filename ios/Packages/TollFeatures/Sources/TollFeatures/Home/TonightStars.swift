import SwiftUI
import TollCore
import TollUI

/// Tonight's background stars (D144): under the status bar's room, never in it, kept from behind
/// whatever Tonight marked with `keepsSkyClear` (`TonightSky.clear`), and fading with the sky into
/// the page. A few have a very soft glow. Still: they don't move with the nebula.
struct TonightStars: View {
  let sky: TonightSky
  let light: TonightSky.Light
  let statusBar: CGFloat
  /// Tonight's words and controls, in points from just under the status bar.
  let clear: [CGRect]
  @Environment(\.colorScheme) private var scheme

  /// Where the sky reaches its middle colour, and where its stars end, as shares of its height.
  static let middle: CGFloat = 0.55
  static let starsEnd: CGFloat = 0.95

  /// Stars and dust fade with the sky as it gives way to the page.
  static func fade(_ share: CGFloat) -> Double {
    Double(min(1, max(0, (starsEnd - share) / (starsEnd - middle))))
  }

  var body: some View {
    Canvas { context, size in
      let field = CGSize(width: size.width, height: size.height * Self.starsEnd - statusBar)
      let boxes = clear.map {
        TonightSky.Box(
          x: Double($0.minX), y: Double($0.minY), width: Double($0.width),
          height: Double($0.height))
      }
      let stars = sky.stars(in: light, dark: scheme == .dark)
      for star in TonightSky.clear(
        stars, width: Double(field.width), height: Double(field.height), of: boxes)
      {
        let point = CGPoint(
          x: CGFloat(star.x) * field.width, y: statusBar + CGFloat(star.y) * field.height)
        let r = CGFloat(star.radius)
        let opacity = star.brightness * Self.fade(point.y / size.height)
        if star.glow {
          // A very soft glow, well inside the room kept clear around words.
          let halo = r * 3.5
          context.fill(
            Path(
              ellipseIn: CGRect(
                x: point.x - halo, y: point.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(
              Gradient(colors: [
                TonightSkyColor.star.opacity(opacity * 0.22), TonightSkyColor.star.opacity(0),
              ]), center: point, startRadius: r * 0.5, endRadius: halo))
        }
        context.fill(
          Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
          with: .color(TonightSkyColor.star.opacity(opacity)))
      }
    }
  }
}
