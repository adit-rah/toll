import Foundation

/// Rain, snow and light that shakes on a wet street.
extension Builder {
  /// Light on water, each stroke brightening and fading in its own time.
  func glint(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living? {
    var builder = self
    var still = layer
    still.glint = nil
    let strokes = builder.elements(still)
    guard !strokes.isEmpty else { return nil }
    let boxes = strokes.map(\.outline.bounds)
    let (x, y) = (boxes.map(\.x).min() ?? 0, boxes.map(\.y).min() ?? 0)
    let area = Box(
      x: x, y: y, width: (boxes.map(\.maxX).max() ?? 0) - x,
      height: (boxes.map(\.maxY).max() ?? 0) - y)
    return Living(moves: moves && !moment.locked, still: anchor, area: area) { seconds in
      strokes.enumerated().map { i, stroke in
        var element = stroke
        element.role = .living
        let turn = (seconds - anchor) / Double(5 + i % 3) + Double(i % 5) / 5
        element.opacity *= 0.81 + 0.19 * cos(2 * .pi * turn)
        return element
      }
    }
  }

  /// Rain and snow. Both have stopped by the lock.
  func fall(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living? {
    guard !moment.locked else { return nil }
    var dice = Dice(layer.seed ?? 0)
    let (width, height, k) = (stage.width, stage.height, stage.scale)
    let count = Double(layer.count ?? 100) * width / 390 * height / 844 * (1 - moment.last)
    let slant = layer.slant ?? 0
    let streak = layer.size.map { $0 * k }
    let sway = (layer.sway ?? 0) * k
    let speed = layer.speed ?? 20
    let quiet = wordsEnd ?? (stage.isPage ? Tuning.skyTop : nil)
    let drops = (0..<max(0, Int(count))).map { _ in
      (x: dice.between(-20, width + height * slant), y: dice.between(0, height), size: dice.roll())
    }
    let color = palette.named((layer.paint?.first ?? "white")[...])
    // Rain and snow are everywhere.
    let area = Box(x: 0, y: 0, width: width, height: height)
    return Living(moves: moves, still: anchor, area: area) { seconds in
      drops.compactMap { drop in
        let y = (drop.y + speed * (seconds - anchor)).wrapped(height)
        let x = drop.x - slant * y + sway * sin((seconds + drop.y) * 2 * .pi / 9)
        // None behind the words, and it thins toward them.
        let shade =
          quiet.map { y.ramp(from: $0 + Tuning.speck, to: $0 + Tuning.quietEdge) } ?? 1
        guard shade > 0 else { return nil }
        if let streak {
          let length = streak * (0.35 + 0.65 * drop.size)
          var line = Element(
            .living,
            .path([.move(Point(x, y)), .line(Point(x - length * slant, y + length))]),
            .solid(color), opacity: (0.05 + 0.15 * drop.size) * shade)
          line.stroke = 0.6 * max(k, 0.8)
          return line
        }
        let r = (0.6 + 1.3 * drop.size * drop.size) * max(k, 0.7)
        return Element(
          .living, .ellipse(Box(x: x - r, y: y - r, width: r * 2, height: r * 2)), .solid(color),
          opacity: (0.18 + 0.42 * drop.size) * shade)
      }
    }
  }
}
