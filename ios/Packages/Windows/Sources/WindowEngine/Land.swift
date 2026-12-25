import Foundation

/// Land made from a seed: real roofs, and mountain lines.
enum Land {
  struct Wall {
    var x: Double
    var width: Double
    var top: Double
  }

  /// Flat parapets, a few pitches, chimneys, a mast now and then. Straight lines only.
  static func roofline(
    width: Double, base: Double, seed: Int, heights: (Double, Double), widths: (Double, Double),
    scale: Double, pitched: Double, mast: Bool
  ) -> (steps: [Step], walls: [Wall]) {
    var dice = Dice(seed)
    var x = -dice.between(4, 20)
    var steps: [Step] = [.move(Point(-4, base + 400))]
    var walls: [Wall] = []
    var last = Point(-4, base + 400)
    func line(_ px: Double, _ py: Double) {
      last = Point(px, py)
      steps.append(.line(last))
    }
    while x < width + 6 {
      let w = dice.between(widths.0, widths.1)
      let top = base - dice.between(heights.0, heights.1)
      line(x, top)
      if dice.roll() < pitched {
        let peakX = x + w * dice.between(0.42, 0.58)
        line(peakX, top - w * dice.between(0.22, 0.36))
        line(x + w, top)
      } else {
        if dice.roll() < 0.6 {
          let c = x + w * dice.between(0.15, 0.7)
          let chimneyWidth = dice.between(3, 6) * scale
          let chimneyHeight = dice.between(6, 13) * scale
          line(c, last.y)
          line(c, top - chimneyHeight)
          line(c + chimneyWidth, top - chimneyHeight)
          line(c + chimneyWidth, top)
        }
        if dice.roll() < 0.18 {
          let c = x + w * 0.82
          let height = dice.between(22, 38)
          if mast {
            line(c, last.y)
            line(c, top - height * scale)
            line(c + scale, top - height * scale)
            line(c + scale, top)
          }
        }
        line(x + w, last.y)
      }
      walls.append(Wall(x: x, width: w, top: top))
      x += w
    }
    line(last.x, base + 400)
    steps.append(.close)
    return (steps, walls)
  }

  /// A mountain line by halving and nudging: no two alike, none of them round.
  static func ridge(
    width: Double, base: Double, amplitude: Double, seed: Int, roughness: Double, bottom: Double,
    loops: Bool = false
  ) -> [Step] {
    var dice = Dice(seed)
    var heights = [dice.between(-1, 1) * amplitude, dice.between(-1, 1) * amplitude]
    var reach = amplitude
    for _ in 0..<7 {
      var next: [Double] = []
      for i in 0..<(heights.count - 1) {
        next.append(heights[i])
        next.append((heights[i] + heights[i + 1]) / 2 + dice.between(-1, 1) * reach)
      }
      next.append(heights[heights.count - 1])
      heights = next
      reach *= roughness
    }
    var points = heights.enumerated().map { i, v in
      Point(width * Double(i) / Double(heights.count - 1), base + v)
    }
    // There and back again, which ends where it began.
    if loops { points += points.dropLast().reversed().map { Point(2 * width - $0.x, $0.y) } }
    return filled(points, to: bottom)
  }

  /// A drawn line made craggy: each stretch halved and nudged, four times over.
  static func rough(_ drawn: [Point], amplitude: Double, seed: Int, bottom: Double) -> [Step] {
    var dice = Dice(seed)
    var points = drawn
    var reach = amplitude
    for _ in 0..<4 {
      var next: [Point] = []
      for (a, b) in zip(points, points.dropFirst()) {
        let x = (a.x + b.x) / 2 + dice.between(-0.12, 0.12) * (b.x - a.x)
        next += [a, Point(x, (a.y + b.y) / 2 + dice.between(-1, 1) * reach)]
      }
      points = next + points.suffix(1)
      reach *= 0.55
    }
    return filled(points, to: bottom)
  }

  /// A line with everything under it, down to `bottom`.
  private static func filled(_ points: [Point], to bottom: Double) -> [Step] {
    guard let first = points.first, let last = points.last else { return [] }
    return [.move(Point(first.x, bottom))] + points.map { .line($0) }
      + [.line(Point(last.x, bottom)), .close]
  }

  /// A circle or an oval, as four curves.
  static func circle(_ c: Point, rx: Double, ry: Double) -> [Step] {
    let (hx, hy) = (rx * 0.5523, ry * 0.5523)
    let (left, right) = (Point(c.x - rx, c.y), Point(c.x + rx, c.y))
    let (top, bottom) = (Point(c.x, c.y - ry), Point(c.x, c.y + ry))
    return [
      .move(left), .curve(Point(left.x, c.y - hy), Point(c.x - hx, top.y), top),
      .curve(Point(c.x + hx, top.y), Point(right.x, c.y - hy), right),
      .curve(Point(right.x, c.y + hy), Point(c.x + hx, bottom.y), bottom),
      .curve(Point(c.x - hx, bottom.y), Point(left.x, c.y + hy), left), .close,
    ]
  }
}
