import SwiftUI

/// Horizon, the app icon's art (D125), unified with Dusk's warm plum-to-ember twilight sky, golden
/// horizon glow, layered dusk ridges, and an optical evening star with a delicate 4-point
/// diffraction glint. Framed by a directional specular bevel and soft ambient occlusion (zero in
/// Night mode).
public struct HorizonMark: View {
  let size: CGFloat
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.displayScale) private var displayScale

  public init(size: CGFloat = 80) {
    self.size = size
  }

  public var body: some View {
    let shape = RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
    Canvas { context, canvas in
      let scale = canvas.width / 1024
      context.scaleBy(x: scale, y: scale)
      Self.draw(in: &context)
    }
    .frame(width: size, height: size)
    .clipShape(shape)
    .overlay {
      shape.strokeBorder(
        LinearGradient(
          stops: [
            .init(
              color: Color(red: 0.96, green: 0.89, blue: 0.78).opacity(isNight ? 0.16 : 0.34),
              location: 0),
            .init(color: Color.white.opacity(isNight ? 0.04 : 0.08), location: 0.45),
            .init(color: Color.black.opacity(0.45), location: 1),
          ],
          startPoint: .topLeading, endPoint: .bottomTrailing),
        lineWidth: max(1 / displayScale, 0.75))
    }
    .shadow(
      color: isNight || contrast == .increased
        ? .clear : .black.opacity(scheme == .dark ? 0.42 : 0.18),
      radius: scheme == .dark ? 14 : 10, y: scheme == .dark ? 6 : 4
    )
    .accessibilityHidden(true)
  }

  private static func draw(in context: inout GraphicsContext) {
    let whole = Path(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    // Warm plum-to-ember twilight sky matching Tonight and Your sky.
    context.fill(
      whole,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: SkyColor.hex(0x090507), location: 0),
          .init(color: SkyColor.hex(0x1B0D12), location: 0.34),
          .init(color: SkyColor.hex(0x35191A), location: 0.62),
          .init(color: SkyColor.hex(0x5A2C22), location: 0.84),
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 1024)))
    let amber = SkyColor.hex(0xE9B96E)
    let ember = SkyColor.hex(0xD97E46)
    // Broad ember aura rising softly from the dusk horizon.
    context.drawLayer { aura in
      aura.translateBy(x: 512, y: 785)
      aura.scaleBy(x: 1, y: 460 / 760)
      aura.fill(
        Path(ellipseIn: CGRect(x: -760, y: -760, width: 1520, height: 1520)),
        with: .radialGradient(
          Gradient(stops: [
            .init(color: ember.opacity(0.45), location: 0),
            .init(color: ember.opacity(0.18), location: 0.45),
            .init(color: ember.opacity(0), location: 1),
          ]), center: .zero, startRadius: 0, endRadius: 760))
    }
    // Golden-amber core glow along the horizon's middle.
    context.drawLayer { glow in
      glow.translateBy(x: 512, y: 790)
      glow.scaleBy(x: 1, y: 380 / 640)
      glow.fill(
        Path(ellipseIn: CGRect(x: -640, y: -640, width: 1280, height: 1280)),
        with: .radialGradient(
          Gradient(stops: [
            .init(color: amber.opacity(0.95), location: 0),
            .init(color: amber.opacity(0.50), location: 0.38),
            .init(color: amber.opacity(0), location: 1),
          ]), center: .zero, startRadius: 0, endRadius: 640))
    }
    // Distant dusk ridge catching a faint warm rim along its crest.
    let farHill = hill(
      from: 748, CGPoint(x: 180, y: 716), CGPoint(x: 340, y: 728), CGPoint(x: 520, y: 748),
      CGPoint(x: 830, y: 704), CGPoint(x: 1024, y: 728))
    context.fill(farHill, with: .color(SkyColor.hex(0x241615)))
    context.drawLayer { rim in
      rim.addFilter(.blur(radius: 10))
      rim.stroke(
        hillCrest(
          from: 748, CGPoint(x: 180, y: 716), CGPoint(x: 340, y: 728), CGPoint(x: 520, y: 748),
          CGPoint(x: 830, y: 704), CGPoint(x: 1024, y: 728)),
        with: .color(amber.opacity(0.32)), lineWidth: 14)
    }
    context.fill(
      hill(
        from: 800, CGPoint(x: 230, y: 748), CGPoint(x: 430, y: 752), CGPoint(x: 620, y: 778),
        CGPoint(x: 900, y: 806), CGPoint(x: 1024, y: 770)),
      with: .color(SkyColor.hex(0x131210)))
    let starlight = SkyColor.hex(0xF2E6D4)
    context.fill(disc(300, 250, 14), with: .color(starlight.opacity(0.9)))
    context.fill(disc(420, 470, 10), with: .color(starlight.opacity(0.72)))
    // Evening star: soft radial PSF halo, subtle 4-point diffraction cross, crisp amber disc.
    let star = CGPoint(x: 662, y: 356)
    context.fill(
      disc(star.x, star.y, 170),
      with: .radialGradient(
        Gradient(stops: [
          .init(color: amber.opacity(0.55), location: 0),
          .init(color: amber.opacity(0.18), location: 0.42),
          .init(color: amber.opacity(0), location: 1),
        ]), center: star, startRadius: 0, endRadius: 170))
    drawSpike(in: &context, at: star, length: 120, horizontal: true, color: amber.opacity(0.32))
    drawSpike(in: &context, at: star, length: 120, horizontal: false, color: amber.opacity(0.32))
    context.fill(disc(star.x, star.y, 50), with: .color(amber))
    context.fill(
      disc(star.x - 10, star.y - 10, 22),
      with: .color(SkyColor.hex(0xFFF3DC).opacity(0.45)))
  }

  private static func drawSpike(
    in context: inout GraphicsContext, at c: CGPoint, length: CGFloat, horizontal: Bool,
    color: Color
  ) {
    let start = horizontal ? CGPoint(x: c.x - length, y: c.y) : CGPoint(x: c.x, y: c.y - length)
    let end = horizontal ? CGPoint(x: c.x + length, y: c.y) : CGPoint(x: c.x, y: c.y + length)
    var line = Path()
    line.move(to: start)
    line.addLine(to: end)
    context.stroke(
      line,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0),
          .init(color: color, location: 0.5),
          .init(color: .clear, location: 1),
        ]), startPoint: start, endPoint: end),
      lineWidth: 10)
  }

  private static func hillCrest(
    from left: CGFloat, _ c1: CGPoint, _ c2: CGPoint, _ middle: CGPoint, _ c4: CGPoint,
    _ right: CGPoint
  ) -> Path {
    var path = Path()
    path.move(to: CGPoint(x: 0, y: left))
    path.addCurve(to: middle, control1: c1, control2: c2)
    path.addCurve(
      to: right, control1: CGPoint(x: 2 * middle.x - c2.x, y: 2 * middle.y - c2.y), control2: c4)
    return path
  }

  private static func hill(
    from left: CGFloat, _ c1: CGPoint, _ c2: CGPoint, _ middle: CGPoint, _ c4: CGPoint,
    _ right: CGPoint
  ) -> Path {
    var path = hillCrest(from: left, c1, c2, middle, c4, right)
    path.addLine(to: CGPoint(x: 1024, y: 1024))
    path.addLine(to: CGPoint(x: 0, y: 1024))
    path.closeSubpath()
    return path
  }

  private static func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
  }
}
