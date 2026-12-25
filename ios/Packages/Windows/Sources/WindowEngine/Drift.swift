import Foundation

/// A part that turns and shifts over and over: an oar, someone leaning into a stroke.
struct Swing: Decodable, Sendable {
  /// The point it turns about.
  var about: String
  /// Seconds for one round.
  var every: Double
  /// Places along the round: how far through it, points right, points down, degrees clockwise.
  var keys: [[Double]]

  /// Between two keys it eases in and out.
  func pose(at share: Double) -> (x: Double, y: Double, degrees: Double) {
    let full = keys.filter { $0.count == 4 }
    guard let i = full.firstIndex(where: { $0[0] >= share }), i > 0 else {
      let k = full.first ?? [0, 0, 0, 0]
      return (k[1], k[2], k[3])
    }
    let (a, b) = (full[i - 1], full[i])
    let u = ((share - a[0]) / max(0.0001, b[0] - a[0])).clamped()
    let t = u * u * (3 - 2 * u)
    return (a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t)
  }
}

/// One shape of a moving thing and what it does on top of travelling.
private struct Part {
  var element: Element
  /// Land the light goes behind, which covers it like any other land.
  var hides = false
  var swings: [(swing: Swing, about: Point)]

  func element(at time: Double) -> Element {
    var out = element
    for (swing, about) in swings {
      let pose = swing.pose(at: time.wrapped(swing.every) / swing.every)
      out.outline = out.outline.turned(degrees: pose.degrees, about: about)
        .moved(x: pose.x, y: pose.y)
    }
    return out
  }
}

extension Builder {
  private func point(_ text: String?) -> Point {
    self.text.points(text ?? "0 0 0").first ?? Point(0, horizon)
  }

  private func parts(_ layer: WindowSpec.Layer) -> [Part] {
    var builder = self
    func swing(_ s: Swing?) -> [(Swing, Point)] {
      guard var s else { return [] }
      s.keys = s.keys.map { $0.count == 4 ? [$0[0], $0[1] * k, $0[2] * k, $0[3]] : $0 }
      return [(s, point(s.about))]
    }
    return (layer.layers ?? []).flatMap { child in
      // A part's own movement first, then the whole thing's.
      let swings = swing(child.swing) + swing(layer.swing)
      return builder.elements(child).map {
        Part(element: $0, hides: child.hides == true, swings: swings)
      }
    }
  }

  /// What the light has to get behind, for land that goes by: it's never higher than its lowest.
  func movingHides(_ layer: WindowSpec.Layer, moving: Bool) -> [Outline] {
    guard layer.kind == .drift, let every = layer.every, shows(layer) else { return [] }
    var builder = self
    builder.hiding = []
    for child in layer.layers ?? [] { _ = builder.elements(child) }
    guard moving else { return builder.hiding }
    let period = every * stage.width
    guard let lowest = Skyline.lowest(builder.hiding, from: 0, to: period) else { return [] }
    let box = Box(x: 0, y: lowest, width: stage.width, height: max(1, stage.height - lowest))
    return [.rect(box, corner: 0)]
  }

  /// Something that crosses at a steady speed and comes in again from the other side, or, with
  /// `every`, land that goes by without end. It's timed back from the lock.
  func drift(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living {
    let parts = parts(layer)
    let speed = (layer.speed ?? 2) * stage.width / 390
    let period = layer.every.map { $0 * stage.width }
    let margin = (layer.margin ?? 30) * stage.scale
    let from = -margin
    let span = stage.width + 2 * margin
    let rest = (layer.rest ?? 0.5) * stage.width
    let origin = point(layer.about)
    let (lower, size) = (
      (layer.arrive?.first ?? 0) * stage.scale, layer.arrive?.dropFirst().first ?? 1
    )
    // How long its last crossing to the resting place takes.
    let approach = speed > 0 ? (rest - from) / speed : 0
    let (width, still) = (stage.width, moves && !moment.locked)

    @Sendable func draw(_ seconds: Double) -> [Element] {
      let time = seconds - anchor
      let shapes = parts.map { $0.element(at: time) }
      if let period, period > 0 {
        let offset = (speed * time).wrapped(period)
        return zip(shapes, parts).flatMap { shape, part in
          let box = shape.outline.bounds
          let first = Int(((-box.maxX - offset) / period).rounded(.up))
          let last = Int(((width - box.x - offset) / period).rounded(.down))
          return stride(from: first, through: last, by: 1).map { n in
            var copy = shape
            copy.role = part.hides ? .land : .living
            copy.outline = copy.outline.moved(x: offset + Double(n) * period, y: 0)
            return copy
          }
        }
      }
      // On its last crossing it comes to where it rests, a little at a time.
      let near = approach > 0 ? 1 - (-time / approach).clamped() : 1
      let x = from + (speed * time + rest - from).wrapped(span)
      return shapes.map {
        var element = $0
        element.role = .living
        element.outline = element.outline.scaled(1 + (size - 1) * near, about: origin)
          .moved(x: x, y: lower * near)
        if let width = element.stroke { element.stroke = width * (1 + (size - 1) * near) }
        return element
      }
    }

    // Everywhere it can be: at both ends of every movement, and going and coming to rest.
    var boxes = parts.flatMap { part -> [Box] in
      let round = part.swings.first?.swing.every ?? 1
      return (0..<(part.swings.isEmpty ? 1 : 40)).map {
        part.element(at: round * Double($0) / 40).outline.bounds
      }
    }
    if size != 1 || lower != 0 {
      boxes += boxes.map {
        let a = Point(origin.x + ($0.x - origin.x) * size, origin.y + ($0.y - origin.y) * size)
        return Box(x: a.x, y: a.y + lower, width: $0.width * size, height: $0.height * size)
      }
    }
    let top = boxes.map(\.y).min() ?? 0
    let bottom = boxes.map(\.maxY).max() ?? 0
    let area = Box(x: 0, y: top - 2, width: stage.width, height: bottom - top + 4)
    return Living(moves: still, still: anchor, area: area, draw: draw)
  }
}
