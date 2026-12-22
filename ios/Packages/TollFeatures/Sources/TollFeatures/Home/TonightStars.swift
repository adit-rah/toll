import SwiftUI
import TollCore
import TollUI

/// Tonight's background stars (D144): under the status bar's room, kept from behind whatever
/// Tonight marked with `keepsSkyClear` (`TonightSky.clear`), and fading with the sky into the page.
/// Rendered with a two-zone optical point-spread function (crisp pinpoint core + soft radial halo),
/// subtle stellar temperature variance, and a delicate 4-point diffraction cross on glowing stars.
struct TonightStars: View {
  let sky: TonightSky
  let light: TonightSky.Light
  let statusBar: CGFloat
  /// Tonight's words and controls, in points from just under the status bar.
  let clear: [CGRect]
  /// The few glowing stars, or all the others: each is a layer of its own depth (D169).
  let glowing: Bool
  @Environment(\.colorScheme) private var scheme

  /// Where the sky reaches its middle colour, and where its stars end, as shares of its height.
  static let middle: CGFloat = 0.55
  static let starsEnd: CGFloat = 0.95

  /// Stars and dust fade with the sky as it gives way to the page.
  static func fade(_ share: CGFloat) -> Double {
    Double(min(1, max(0, (starsEnd - share) / (starsEnd - middle))))
  }

  var body: some View {
    // Room each side, so a layer the tilt moves never shows its edge.
    let room = CGFloat(TollConfig.defaults.sky.tonightTiltDust)
    Canvas { context, canvas in
      context.translateBy(x: room, y: 0)
      let size = CGSize(width: canvas.width - room * 2, height: canvas.height)
      let field = CGSize(width: size.width, height: size.height * Self.starsEnd - statusBar)
      let boxes = clear.map {
        TonightSky.Box(
          x: Double($0.minX), y: Double($0.minY), width: Double($0.width),
          height: Double($0.height))
      }
      let stars = sky.stars(in: light, dark: scheme == .dark)
      for star in TonightSky.clear(
        stars, width: Double(field.width), height: Double(field.height), of: boxes)
      where star.glow == glowing {
        let point = CGPoint(
          x: CGFloat(star.x) * field.width, y: statusBar + CGFloat(star.y) * field.height)
        let r = CGFloat(star.radius)
        let opacity = star.brightness * Self.fade(point.y / size.height)
        let colour = Self.tint(for: star)
        if star.glow {
          // Two-zone PSF halo plus a delicate 4-point diffraction glint.
          let halo = r * CGFloat(TonightSky.haloReach)
          context.fill(
            Path(
              ellipseIn: CGRect(
                x: point.x - halo, y: point.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(
              Gradient(stops: [
                .init(color: colour.opacity(opacity * 0.34), location: 0),
                .init(color: colour.opacity(opacity * 0.12), location: 0.38),
                .init(color: colour.opacity(0), location: 1),
              ]), center: point, startRadius: r * 0.25, endRadius: halo))
          Self.drawGlint(in: &context, at: point, length: r * 4.8, colour: colour, opacity: opacity)
        }
        // Crisp optical core with a slightly brighter center pixel.
        context.fill(
          Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
          with: .color(colour.opacity(opacity)))
        let core = r * 0.52
        context.fill(
          Path(
            ellipseIn: CGRect(
              x: point.x - core, y: point.y - core, width: core * 2, height: core * 2)),
          with: .color(Color.white.opacity(opacity * 0.55)))
      }
    }
    .padding(.horizontal, -room)
  }

  /// A slightly cooler or warmer white, set by the star's own place: its position in the list
  /// changes as words come and go, and would change its colour.
  private static func tint(for star: TonightSky.Star) -> Color {
    switch Int((star.x * 9973).rounded()) % 5 {
    case 0: Color(red: 0.90, green: 0.92, blue: 0.98)
    case 2: Color(red: 0.97, green: 0.90, blue: 0.78)
    case 4: Color(red: 0.99, green: 0.87, blue: 0.71)
    default: TonightSkyColor.star
    }
  }

  private static func drawGlint(
    in context: inout GraphicsContext, at c: CGPoint, length: CGFloat, colour: Color,
    opacity: Double
  ) {
    let alpha = opacity * 0.20
    let hStart = CGPoint(x: c.x - length, y: c.y)
    let hEnd = CGPoint(x: c.x + length, y: c.y)
    var h = Path()
    h.move(to: hStart)
    h.addLine(to: hEnd)
    context.stroke(
      h,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0),
          .init(color: colour.opacity(alpha), location: 0.5),
          .init(color: .clear, location: 1),
        ]), startPoint: hStart, endPoint: hEnd),
      lineWidth: 0.6)

    let vStart = CGPoint(x: c.x, y: c.y - length)
    let vEnd = CGPoint(x: c.x, y: c.y + length)
    var v = Path()
    v.move(to: vStart)
    v.addLine(to: vEnd)
    context.stroke(
      v,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0),
          .init(color: colour.opacity(alpha), location: 0.5),
          .init(color: .clear, location: 1),
        ]), startPoint: vStart, endPoint: vEnd),
      lineWidth: 0.6)
  }
}
