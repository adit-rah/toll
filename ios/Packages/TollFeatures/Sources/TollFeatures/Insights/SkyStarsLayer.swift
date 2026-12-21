import SwiftUI
import TollCore
import TollUI

/// Your sky's lit stars (D79): two-zone optical PSF stars tinted by their real B–V index, delicate
/// 4-point diffraction glints on 1st-magnitude stars, softly tapered constellation lines (with a
/// faint luminous bloom when tapped), and legible spaced-capital names.
struct SkyStarsLayer: View {
  let drawing: Sky.Drawing
  let layout: SkyLayout
  let light: SkyLight
  var names = true
  /// The figures drawn bright.
  var bright: Set<Constellation> = []
  /// The land's height at the bottom, which names keep above.
  var ground: CGFloat = 0
  @Environment(\.tollWordless) private var wordless

  var body: some View {
    ZStack {
      Canvas { context, size in
        draw(
          nil, line: SkyColor.line, name: SkyColor.palette(light).name, bloom: false,
          in: &context, size: size)
      }
      ForEach(figures, id: \.self) { figure in
        Canvas { context, size in
          draw(
            figure, line: SkyColor.lineBright, name: SkyColor.nameBright, bloom: true,
            in: &context, size: size)
        }
        .opacity(bright.contains(figure) ? 1 : 0)
      }
      Canvas { context, _ in
        let style = SkyStarStyle(layout: layout)
        for (index, star) in drawing.stars.enumerated() where index != drawing.newest {
          let tint = StarColour.tint(bv: star.bv, amount: 0.48)
          let colour = Color(red: tint.red, green: tint.green, blue: tint.blue)
          style.draw(star, colour: colour, in: &context, glint: star.magnitude <= 1.1)
        }
      }
    }
    .animation(Motion.stateChange, value: bright)
  }

  private var figures: [Constellation] {
    var seen = Set<Constellation>()
    return (drawing.lines.map(\.constellation) + drawing.names.map(\.constellation))
      .filter { seen.insert($0).inserted }
  }

  private func draw(
    _ figure: Constellation?, line lineColour: Color, name nameColour: Color, bloom: Bool,
    in context: inout GraphicsContext, size: CGSize
  ) {
    let style = SkyStarStyle(layout: layout)
    for line in drawing.lines
    where !touchesNewest(line) && (figure == nil || line.constellation == figure) {
      let a = drawing.stars[line.from]
      let b = drawing.stars[line.to]
      guard let endpoints = style.endpoints(a, b) else { continue }
      var path = Path()
      path.move(to: endpoints.0)
      path.addLine(to: endpoints.1)
      if bloom {
        context.drawLayer { layer in
          layer.addFilter(.blur(radius: 1.5))
          layer.stroke(path, with: .color(lineColour.opacity(0.24)), lineWidth: style.lineWidth * 4)
        }
      }
      // Softly tapered gradient stroke: faintest near star gaps, clearest mid-span.
      context.stroke(
        path,
        with: .linearGradient(
          Gradient(stops: [
            .init(color: lineColour.opacity(0.55), location: 0),
            .init(color: lineColour, location: 0.5),
            .init(color: lineColour.opacity(0.55), location: 1),
          ]), startPoint: endpoints.0, endPoint: endpoints.1),
        lineWidth: style.lineWidth)
    }
    guard names else { return }
    for (name, spot) in spots(style: style, in: context, size: size)
    where figure == nil || name.constellation == figure {
      if wordless {
        let bar = CGRect(x: spot.minX, y: spot.midY - 2.5, width: spot.width, height: 5)
        context.fill(Path(roundedRect: bar, cornerRadius: 2.5), with: .color(nameColour))
      } else {
        let resolved = context.resolve(text(name, colour: nameColour))
        context.drawLayer { layer in
          layer.addFilter(.shadow(color: .black.opacity(0.60), radius: 2.5))
          layer.draw(resolved, at: CGPoint(x: spot.midX, y: spot.midY), anchor: .center)
        }
      }
    }
  }

  private func touchesNewest(_ line: Sky.Line) -> Bool {
    line.from == drawing.newest || line.to == drawing.newest
  }

  private func text(_ name: Sky.Name, colour: Color) -> Text {
    Text(name.text.uppercased())
      .font(.system(size: 9, weight: .medium))
      .tracking(1.4)
      .foregroundStyle(colour)
  }

  private func spots(style: SkyStarStyle, in context: GraphicsContext, size: CGSize)
    -> [(Sky.Name, CGRect)]
  {
    var placed: [(Sky.Name, CGRect)] = []
    for name in drawing.names {
      let measured = context.resolve(text(name, colour: SkyColor.line))
        .measure(in: CGSize(width: 300, height: 40))
      let x = min(
        max(layout.x(name.x), measured.width / 2 + 6), size.width - measured.width / 2 - 6)
      func rect(above: Bool) -> CGRect {
        let edge = layout.y(above ? name.top : name.bottom)
        let y = edge + (above ? -1 : 1) * (8 + measured.height / 2)
        return CGRect(
          x: x - measured.width / 2, y: y - measured.height / 2, width: measured.width,
          height: measured.height)
      }
      func clear(_ candidate: CGRect) -> Bool {
        let room = candidate.insetBy(dx: -4, dy: -2)
        return candidate.minY > 0 && candidate.maxY < size.height - ground
          && !placed.contains { $0.1.intersects(room) }
          && !drawing.stars.contains { room.contains(style.point($0)) }
      }
      if let spot = [rect(above: name.above), rect(above: !name.above)].first(where: clear) {
        placed.append((name, spot))
      }
    }
    return placed
  }
}

/// How stars and lines are drawn at a layout's scale, shared by the sky and its newest star.
struct SkyStarStyle {
  let layout: SkyLayout

  var grow: CGFloat { min(1.5, max(0.75, CGFloat((layout.scale / 313).squareRoot()))) }
  var lineWidth: CGFloat { 0.7 * grow }

  func point(_ star: Sky.Star) -> CGPoint {
    CGPoint(x: layout.x(star.x), y: layout.y(star.y))
  }

  func radius(_ star: Sky.Star) -> CGFloat {
    let base = min(2.6, max(0.75, 2.05 - 0.3 * CGFloat(star.magnitude)))
    return base * grow * min(1.45, 1 + 0.15 * CGFloat(star.times - 1))
  }

  func endpoints(_ a: Sky.Star, _ b: Sky.Star) -> (CGPoint, CGPoint)? {
    let pa = point(a)
    let pb = point(b)
    let length = hypot(pb.x - pa.x, pb.y - pa.y)
    let gapA = radius(a) + 3 * grow
    let gapB = radius(b) + 3 * grow
    guard length > gapA + gapB else { return nil }
    let ux = (pb.x - pa.x) / length
    let uy = (pb.y - pa.y) / length
    return (
      CGPoint(x: pa.x + ux * gapA, y: pa.y + uy * gapA),
      CGPoint(x: pb.x - ux * gapB, y: pb.y - uy * gapB)
    )
  }

  func line(_ a: Sky.Star, _ b: Sky.Star) -> Path? {
    guard let ends = endpoints(a, b) else { return nil }
    var path = Path()
    path.move(to: ends.0)
    path.addLine(to: ends.1)
    return path
  }

  /// Two-zone optical PSF halo, crisp star disc, bright core pinpoint, and optional 4-point
  /// diffraction cross for bright stars.
  func draw(
    _ star: Sky.Star, colour: Color, in context: inout GraphicsContext, glow: CGFloat = 0.34,
    glint: Bool = false
  ) {
    let centre = point(star)
    let r = radius(star)
    let halo = r * 4.8
    context.fill(
      Path(
        ellipseIn: CGRect(x: centre.x - halo, y: centre.y - halo, width: halo * 2, height: halo * 2)
      ),
      with: .radialGradient(
        Gradient(stops: [
          .init(color: colour.opacity(glow), location: 0),
          .init(color: colour.opacity(glow * 0.34), location: 0.36),
          .init(color: colour.opacity(0), location: 1),
        ]), center: centre, startRadius: r * 0.25, endRadius: halo))
    if glint {
      let span = r * 5.2
      drawSpike(in: &context, at: centre, span: span, horizontal: true, colour: colour)
      drawSpike(in: &context, at: centre, span: span, horizontal: false, colour: colour)
    }
    context.fill(
      Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2)),
      with: .color(colour))
    let core = r * 0.48
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: centre.x - core, y: centre.y - core, width: core * 2, height: core * 2)),
      with: .color(Color.white.opacity(0.68)))
  }

  private func drawSpike(
    in context: inout GraphicsContext, at c: CGPoint, span: CGFloat, horizontal: Bool,
    colour: Color
  ) {
    let start = horizontal ? CGPoint(x: c.x - span, y: c.y) : CGPoint(x: c.x, y: c.y - span)
    let end = horizontal ? CGPoint(x: c.x + span, y: c.y) : CGPoint(x: c.x, y: c.y + span)
    var line = Path()
    line.move(to: start)
    line.addLine(to: end)
    context.stroke(
      line,
      with: .linearGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0),
          .init(color: colour.opacity(0.28), location: 0.5),
          .init(color: .clear, location: 1),
        ]), startPoint: start, endPoint: end),
      lineWidth: 0.65 * grow)
  }
}

/// The newest star in the accent with its optical glow and diffraction glint, and the lines it
/// adds.
struct SkyNewest: View {
  let drawing: Sky.Drawing
  let layout: SkyLayout
  var star: CGFloat = 1
  var lines: CGFloat = 1
  var linesShown: CGFloat = 1
  var bright: Set<Constellation> = []

  var body: some View {
    if let newest = drawing.newest {
      let style = SkyStarStyle(layout: layout)
      let mark = drawing.stars[newest]
      ZStack {
        ForEach(Array(drawing.lines.enumerated()), id: \.offset) { _, line in
          if line.from == newest || line.to == newest {
            let other = drawing.stars[line.from == newest ? line.to : line.from]
            let segment = Segment(path: style.line(other, mark)).trim(from: 0, to: lines)
            ZStack {
              segment.stroke(SkyColor.line, lineWidth: style.lineWidth)
              segment.stroke(SkyColor.lineBright, lineWidth: style.lineWidth)
                .opacity(bright.contains(line.constellation) ? 1 : 0)
                .animation(Motion.stateChange, value: bright)
            }
            .opacity(linesShown)
          }
        }
        Canvas { context, _ in
          var bright = mark
          bright.magnitude = min(bright.magnitude, 1.2)
          style.draw(bright, colour: SkyColor.newest, in: &context, glow: 0.58, glint: true)
        }
        .opacity(star)
      }
      .allowsHitTesting(false)
    }
  }

  private struct Segment: Shape {
    let path: Path?
    func path(in rect: CGRect) -> Path { path ?? Path() }
  }
}
