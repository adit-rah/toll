import Foundation

public struct Point: Hashable, Sendable {
  public var x: Double
  public var y: Double
  public init(_ x: Double, _ y: Double) {
    self.x = x
    self.y = y
  }
}

public struct Box: Hashable, Sendable {
  public var x: Double
  public var y: Double
  public var width: Double
  public var height: Double
  public init(x: Double, y: Double, width: Double, height: Double) {
    self.x = x
    self.y = y
    self.width = width
    self.height = height
  }
  public var maxX: Double { x + width }
  public var maxY: Double { y + height }
  public var midX: Double { x + width / 2 }
  public var midY: Double { y + height / 2 }
}

public enum Step: Hashable, Sendable {
  case move(Point)
  case line(Point)
  case curve(Point, Point, Point)
  case close
}

/// What gets filled or stroked.
public enum Outline: Hashable, Sendable {
  case path([Step])
  case rect(Box, corner: Double)
  case ellipse(Box)

  public var bounds: Box {
    switch self {
    case .rect(let box, _), .ellipse(let box): return box
    case .path(let steps):
      var points: [Point] = []
      for step in steps {
        switch step {
        case .move(let p), .line(let p): points.append(p)
        case .curve(let a, let b, let p): points += [a, b, p]
        case .close: break
        }
      }
      let xs = points.map(\.x)
      let ys = points.map(\.y)
      let (left, right) = (xs.min() ?? 0, xs.max() ?? 0)
      let (top, bottom) = (ys.min() ?? 0, ys.max() ?? 0)
      return Box(x: left, y: top, width: right - left, height: bottom - top)
    }
  }

  /// The path as straight pieces, to find where its top edge is.
  func edges() -> [(Point, Point)] {
    guard case .path(let steps) = self else {
      let b = bounds
      let corners = [
        Point(b.x, b.y), Point(b.maxX, b.y), Point(b.maxX, b.maxY), Point(b.x, b.maxY),
      ]
      return zip(corners, corners.dropFirst() + [corners[0]]).map { ($0, $1) }
    }
    var out: [(Point, Point)] = []
    var at = Point(0, 0)
    var start = at
    for step in steps {
      switch step {
      case .move(let p): (at, start) = (p, p)
      case .line(let p):
        out.append((at, p))
        at = p
      case .curve(let a, let b, let p):
        let from = at
        for i in 1...24 {
          let t = Double(i) / 24
          let u = 1 - t
          let next = Point(
            u * u * u * from.x + 3 * u * u * t * a.x + 3 * u * t * t * b.x + t * t * t * p.x,
            u * u * u * from.y + 3 * u * u * t * a.y + 3 * u * t * t * b.y + t * t * t * p.y)
          out.append((at, next))
          at = next
        }
      case .close:
        out.append((at, start))
        at = start
      }
    }
    return out
  }

  func moved(x dx: Double, y dy: Double) -> Outline {
    changed { Point($0.x + dx, $0.y + dy) }
  }

  /// Turned about a point, clockwise. Only a path can lean; boxes keep upright.
  func turned(degrees: Double, about o: Point) -> Outline {
    let (c, s) = (cos(degrees * .pi / 180), sin(degrees * .pi / 180))
    return changed {
      Point(o.x + ($0.x - o.x) * c - ($0.y - o.y) * s, o.y + ($0.x - o.x) * s + ($0.y - o.y) * c)
    }
  }

  func scaled(_ size: Double, about o: Point) -> Outline {
    changed { Point(o.x + ($0.x - o.x) * size, o.y + ($0.y - o.y) * size) }
  }

  /// Every point moved by the same rule.
  func changed(_ shift: (Point) -> Point) -> Outline {
    switch self {
    case .rect(let b, let corner):
      let (a, z) = (shift(Point(b.x, b.y)), shift(Point(b.maxX, b.maxY)))
      return .rect(Box(x: a.x, y: a.y, width: z.x - a.x, height: z.y - a.y), corner: corner)
    case .ellipse(let b):
      let (a, z) = (shift(Point(b.x, b.y)), shift(Point(b.maxX, b.maxY)))
      return .ellipse(Box(x: a.x, y: a.y, width: z.x - a.x, height: z.y - a.y))
    case .path(let steps):
      return .path(
        steps.map {
          switch $0 {
          case .move(let p): .move(shift(p))
          case .line(let p): .line(shift(p))
          case .curve(let a, let b, let p): .curve(shift(a), shift(b), shift(p))
          case .close: .close
          }
        })
    }
  }
}
