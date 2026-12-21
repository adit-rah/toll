import SwiftUI
import TollCore
import TollUI

/// The night behind the stars: GPU-rendered twilight dome, curved horizon airglow, volumetric Milky
/// Way band with dark cosmic dust rifts, IGN dithering, and fine fixed dust (`SkyDust`). A plain
/// `Canvas` sits underneath so `ImageRenderer` snapshots stay complete even without GPU shaders.
struct SkyBackdrop: View {
  let light: SkyLight
  /// The dust and the band read as noise on a tile a few points wide.
  var atmosphere = true
  /// The dust and the band fade in over this many points from the top, so the sky's top edge is
  /// its plain top colour and meets the space a pull opens above it without a seam (D154).
  var atmosphereFadeIn: CGFloat = 0
  @Environment(\.tiltSource) private var tiltSource

  var body: some View {
    let palette = SkyColor.palette(light)
    GeometryReader { proxy in
      let size = proxy.size
      let tilt = CGPoint(x: tiltSource?.x ?? 0, y: tiltSource?.y ?? 0)
      ZStack {
        Canvas { context, canvasSize in
          let whole = Path(CGRect(origin: .zero, size: canvasSize))
          context.fill(
            whole,
            with: .linearGradient(
              Gradient(stops: palette.stops), startPoint: CGPoint(x: canvasSize.width / 2, y: 0),
              endPoint: CGPoint(x: canvasSize.width / 2, y: canvasSize.height)))
          glow(palette, in: &context, size: canvasSize)
        }
        .colorEffect(
          DuskShader.yourSky(
            size: size, glowReach: palette.glowReach,
            atmosphereFadeIn: atmosphere ? atmosphereFadeIn : -1,
            tilt: tilt, ditherStrength: 1.0,
            stop0: palette.stops[0].color,
            stop1: palette.stops[min(1, palette.stops.count - 1)].color,
            stop2: palette.stops[min(2, palette.stops.count - 1)].color,
            stop3: palette.stops.last?.color ?? palette.stops[0].color,
            glow: palette.glow, dust: SkyColor.dust))
        if atmosphere {
          dustLayer
        }
      }
    }
  }

  private var dustLayer: some View {
    Canvas { context, size in
      let whole = Path(CGRect(origin: .zero, size: size))
      context.drawLayer { layer in
        for mote in SkyDust.motes {
          let r = mote.size
          layer.fill(
            Path(
              ellipseIn: CGRect(
                x: mote.x * size.width - r, y: mote.y * size.height - r, width: r * 2,
                height: r * 2)),
            with: .color(SkyColor.dust.opacity(mote.brightness)))
        }
        guard atmosphereFadeIn > 0 else { return }
        layer.blendMode = .destinationIn
        layer.fill(
          whole,
          with: .linearGradient(
            Gradient(stops: [
              .init(color: .white.opacity(0), location: 0),
              .init(color: .white, location: min(1, atmosphereFadeIn / max(1, size.height))),
            ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      }
    }
  }

  /// Fallback horizon ellipse for software renderers.
  private func glow(_ palette: SkyColor.Palette, in context: inout GraphicsContext, size: CGSize) {
    let radius = size.width * 0.8
    var layer = context
    layer.translateBy(x: size.width / 2, y: size.height)
    layer.scaleBy(x: 1, y: max(0.01, palette.glowReach * size.height / radius))
    layer.fill(
      Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
      with: .radialGradient(
        Gradient(colors: [palette.glow, palette.glow.opacity(0)]), center: .zero, startRadius: 0,
        endRadius: radius))
  }
}

/// The land under the sky: a distant ridge tinted with atmospheric perspective and a whisper-thin
/// blurred twilight rim catching the glow behind it, grounded by a foreground hill in `land`.
struct SkyHorizon: View {
  var land = TollColor.bg
  var light: SkyLight = .evening

  var body: some View {
    let haze = Self.ridgeHaze(for: light)
    let rimColour = Self.rim(for: light)
    ZStack {
      Canvas { context, size in
        let rect = CGRect(origin: .zero, size: size)
        let farPoints: [(CGFloat, CGFloat)] = [
          (0, 0.34), (0.22, 0.16), (0.55, 0.02), (0.8, 0.2), (1, 0.12),
        ]
        let nearPoints: [(CGFloat, CGFloat)] = [
          (0, 0.62), (0.3, 0.3), (0.62, 0.7), (0.86, 0.5), (1, 0.56),
        ]
        // Distant ridge with atmospheric haze gradient.
        context.fill(
          Hill.closedPath(points: farPoints, in: rect),
          with: .linearGradient(
            Gradient(colors: [haze, land.opacity(0.75)]),
            startPoint: CGPoint(x: rect.midX, y: rect.minY),
            endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
        // Soft blurred rim-light along the distant ridge catching the dusk horizon.
        context.drawLayer { layer in
          layer.addFilter(.blur(radius: 1.6))
          layer.stroke(
            Hill.crestPath(points: farPoints, in: rect),
            with: .color(rimColour.opacity(0.28)), lineWidth: 1.5)
        }
        // Foreground hill grounded in the page's background tone.
        context.fill(Hill.closedPath(points: nearPoints, in: rect), with: .color(land))
        context.stroke(
          Hill.crestPath(points: nearPoints, in: rect),
          with: .color(rimColour.opacity(0.10)), lineWidth: 0.75)
      }
    }
    .accessibilityHidden(true)
  }

  private static func ridgeHaze(for light: SkyLight) -> Color {
    switch light {
    case .evening: SkyColor.hex(0x2D1A18).opacity(0.72)
    case .night: SkyColor.hex(0x1E1222).opacity(0.72)
    case .morning: SkyColor.hex(0x3D2A27).opacity(0.72)
    }
  }

  private static func rim(for light: SkyLight) -> Color {
    switch light {
    case .evening: SkyColor.hex(0xE9B96E)
    case .night: SkyColor.hex(0x9C7598)
    case .morning: SkyColor.hex(0xE8C8B4)
    }
  }

  /// A smooth line through points (across, down; both 0 to 1), closed along the bottom.
  struct Hill: Shape {
    let points: [(CGFloat, CGFloat)]

    func path(in rect: CGRect) -> Path {
      Self.closedPath(points: points, in: rect)
    }

    static func crestPath(points: [(CGFloat, CGFloat)], in rect: CGRect) -> Path {
      var path = Path()
      let at = mapped(points, in: rect)
      guard let first = at.first else { return path }
      path.move(to: first)
      appendCurves(at, to: &path)
      return path
    }

    static func closedPath(points: [(CGFloat, CGFloat)], in rect: CGRect) -> Path {
      var path = Path()
      let at = mapped(points, in: rect)
      guard let first = at.first else { return path }
      path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
      path.addLine(to: first)
      appendCurves(at, to: &path)
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
      path.closeSubpath()
      return path
    }

    private static func mapped(_ points: [(CGFloat, CGFloat)], in rect: CGRect) -> [CGPoint] {
      points.map {
        CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height)
      }
    }

    private static func appendCurves(_ at: [CGPoint], to path: inout Path) {
      for index in 1..<at.count {
        let p0 = at[max(0, index - 2)]
        let p1 = at[index - 1]
        let p2 = at[index]
        let p3 = at[min(at.count - 1, index + 1)]
        path.addCurve(
          to: p2,
          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
      }
    }
  }
}

/// Last night's moon (`Moon`) rendered with the `duskMoon` Metal shader: Lommel-Seeliger regolith
/// shading, procedural lunar maria, feathered terminator, faint earthshine, and multi-zone corona.
struct SkyMoon: View {
  let moon: Moon
  var radius: CGFloat = 11

  var body: some View {
    let side = radius * 7
    let box = CGSize(width: side, height: side)
    Canvas { context, size in
      let centre = CGPoint(x: size.width / 2, y: size.height / 2)
      let whole = CGRect(origin: .zero, size: size)
      context.fill(
        Path(whole),
        with: .radialGradient(
          Gradient(stops: [
            .init(color: SkyColor.moon.opacity(0.06 + 0.12 * moon.fraction), location: 0),
            .init(color: SkyColor.moon.opacity(0.015 + 0.03 * moon.fraction), location: 0.45),
            .init(color: SkyColor.moon.opacity(0.001), location: 1),
          ]), center: centre, startRadius: radius * 0.85, endRadius: side * 0.5))
      let disc = CGRect(
        x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
      context.fill(Path(ellipseIn: disc), with: .color(SkyColor.moon.opacity(0.1)))
      context.fill(lit(centre), with: .color(SkyColor.moon))
    }
    .frame(width: side, height: side)
    .colorEffect(
      DuskShader.moon(
        size: box, radius: radius, terminator: moon.terminator, litOnRight: moon.litOnRight,
        fraction: moon.fraction, color: SkyColor.moon))
    .accessibilityHidden(true)
  }

  /// Fallback phase disc for software renderers.
  private func lit(_ centre: CGPoint) -> Path {
    let side: CGFloat = moon.litOnRight ? 1 : -1
    let terminator = CGFloat(moon.terminator) * radius
    let steps = 48
    var path = Path()
    for step in 0...steps {
      let angle = CGFloat.pi * CGFloat(step) / CGFloat(steps)
      let point = CGPoint(
        x: centre.x + side * radius * sin(angle), y: centre.y - radius * cos(angle))
      if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    for step in stride(from: steps, through: 0, by: -1) {
      let angle = CGFloat.pi * CGFloat(step) / CGFloat(steps)
      path.addLine(
        to: CGPoint(
          x: centre.x + side * terminator * sin(angle), y: centre.y - radius * cos(angle)))
    }
    path.closeSubpath()
    return path
  }
}
