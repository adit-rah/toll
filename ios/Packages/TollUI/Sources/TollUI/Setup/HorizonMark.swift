import SwiftUI

/// Horizon, the app icon's art (D125), drawn as the icon is: the evening sky, the last light over
/// two hills, two stars and the evening star. Welcome shows it where the moon-and-lock tile was
/// (D156), so the first screen shows the thing the person just tapped. Drawn from `docs/icon`'s
/// `default.svg` in its own 1024-point space, in the icon's colours, and kept in step with it.
public struct HorizonMark: View {
  let size: CGFloat

  public init(size: CGFloat = 80) {
    self.size = size
  }

  public var body: some View {
    Canvas { context, canvas in
      let scale = canvas.width / 1024
      context.scaleBy(x: scale, y: scale)
      Self.draw(in: &context)
    }
    .frame(width: size, height: size)
    // iOS's own icon corner, about 22% of the side.
    .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
    .accessibilityHidden(true)
  }

  private static func draw(in context: inout GraphicsContext) {
    let whole = Path(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    context.fill(
      whole,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: SkyColor.hex(0x05070F), location: 0),
          .init(color: SkyColor.hex(0x0C1030), location: 0.34),
          .init(color: SkyColor.hex(0x1F1D47), location: 0.6),
          .init(color: SkyColor.hex(0x3A2B4E), location: 0.78),
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 1024)))
    let amber = SkyColor.hex(0xE9B96E)
    // The last light: an ellipse 640 wide and 380 high round the horizon's middle.
    context.drawLayer { glow in
      glow.translateBy(x: 512, y: 790)
      glow.scaleBy(x: 1, y: 380 / 640)
      glow.fill(
        Path(ellipseIn: CGRect(x: -640, y: -640, width: 1280, height: 1280)),
        with: .radialGradient(
          Gradient(stops: [
            .init(color: amber.opacity(0.95), location: 0),
            .init(color: amber.opacity(0.5225), location: 0.4),
            .init(color: amber.opacity(0), location: 1),
          ]), center: .zero, startRadius: 0, endRadius: 640))
    }
    context.fill(
      hill(
        from: 748, CGPoint(x: 180, y: 716), CGPoint(x: 340, y: 728), CGPoint(x: 520, y: 748),
        CGPoint(x: 830, y: 704), CGPoint(x: 1024, y: 728)),
      with: .color(SkyColor.hex(0x221D2A)))
    context.fill(
      hill(
        from: 800, CGPoint(x: 230, y: 748), CGPoint(x: 430, y: 752), CGPoint(x: 620, y: 778),
        CGPoint(x: 900, y: 806), CGPoint(x: 1024, y: 770)),
      with: .color(SkyColor.hex(0x131210)))
    let starlight = SkyColor.hex(0xEEECE6)
    context.fill(disc(300, 250, 15), with: .color(starlight.opacity(0.9)))
    context.fill(disc(420, 470, 11), with: .color(starlight.opacity(0.7)))
    let star = CGPoint(x: 662, y: 356)
    context.fill(
      disc(star.x, star.y, 150),
      with: .radialGradient(
        Gradient(colors: [amber.opacity(0.55), amber.opacity(0)]), center: star, startRadius: 0,
        endRadius: 150))
    context.fill(disc(star.x, star.y, 52), with: .color(amber))
  }

  /// A hill to the bottom edge: a curve to `middle`, then a smooth one to the right edge, as the
  /// SVG's `C … S …` draws it (the second curve's first control mirrors the first's last).
  private static func hill(
    from left: CGFloat, _ c1: CGPoint, _ c2: CGPoint, _ middle: CGPoint, _ c4: CGPoint,
    _ right: CGPoint
  ) -> Path {
    var path = Path()
    path.move(to: CGPoint(x: 0, y: left))
    path.addCurve(to: middle, control1: c1, control2: c2)
    path.addCurve(
      to: right, control1: CGPoint(x: 2 * middle.x - c2.x, y: 2 * middle.y - c2.y), control2: c4)
    path.addLine(to: CGPoint(x: 1024, y: 1024))
    path.addLine(to: CGPoint(x: 0, y: 1024))
    path.closeSubpath()
    return path
  }

  private static func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
  }
}
