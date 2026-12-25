import Foundation

/// The one small thing that moves. Where it is depends only on the clock and the lock time, so the
/// same second always gives the same picture.
public struct Living: Sendable {
  /// False when it's standing still: there's nothing to redraw.
  public let moves: Bool
  /// Everywhere it can ever be, so only that much has to be redrawn.
  public let area: Box
  private let still: Double
  private let draw: @Sendable (Double) -> [Element]

  init(moves: Bool, still: Double, area: Box, draw: @escaping @Sendable (Double) -> [Element]) {
    self.moves = moves
    self.area = area
    self.still = still
    self.draw = draw
  }

  /// Seconds since 1970. Standing still, every time gives the same answer.
  public func elements(at seconds: Double) -> [Element] { draw(moves ? seconds : still) }
}

extension Builder {
  /// `anchor` is the lock time: things are timed back from it, so they're at their resting place
  /// when it comes without ever hurrying, stopping or turning round.
  func alive(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living? {
    guard shows(layer) else { return nil }
    switch layer.kind {
    case .smoke: return smoke(layer, anchor: anchor, moves: moves)
    case .drift: return drift(layer, anchor: anchor, moves: moves)
    case .fall: return fall(layer, anchor: anchor, moves: moves)
    default: return nil
    }
  }

  /// Many small soft puffs, climbing and leaning, close enough to read as one.
  private func smoke(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living? {
    let text = PathText(
      width: stage.width, horizon: stage.horizon, bottom: stage.height, scale: stage.scale)
    guard !moment.locked, case .move(let chimney)? = text.steps("M \(layer.at ?? "0 0 0")").first,
      chimney.y < stage.height - 30 * stage.scale
    else { return nil }
    // It thins away before the lock and doesn't pop.
    let thickness = 1 - moment.last.ramp(from: 0.5, to: 0.95)
    let color = palette.named((layer.paint?.first ?? "white")[...])
    let k = stage.scale
    var dice = Dice(5)
    let count = Tuning.smokePuffs
    let puffs = (0..<count).map { i in
      let lean = 24 + 7 * sin(Double(i) * 2 * .pi / Double(count) * 2) + dice.between(-1.5, 1.5)
      return (dx: lean * k, dy: -(70 + dice.between(-4, 4)) * k)
    }
    let r = 9.5 * k
    let left = chimney.x + min(0, puffs.map(\.dx).min() ?? 0) - r
    let right = chimney.x + max(0, puffs.map(\.dx).max() ?? 0) + r
    let top = chimney.y + (puffs.map(\.dy).min() ?? 0) - r
    let area = Box(x: left, y: top, width: right - left, height: chimney.y + r - top)
    return Living(moves: moves, still: anchor, area: area) { seconds in
      puffs.enumerated().map { i, puff in
        let period = Tuning.smokeSeconds
        let p =
          (seconds - anchor + Double(i) * period / Double(count)).wrapped(period) / period
        let fade =
          p < 0.08
          ? p / 0.08 : p < 0.55 ? 1 - (p - 0.08) / 0.47 * 0.38 : 0.62 * (1 - (p - 0.55) / 0.45)
        let size = r * (0.22 + 0.78 * p)
        return Element(
          .living,
          .ellipse(
            Box(
              x: chimney.x + puff.dx * p - size, y: chimney.y + puff.dy * p - size,
              width: size * 2, height: size * 2)),
          .radial([Stop(0, color, 0.9), Stop(0.55, color, 0.42), Stop(1, color, 0)]),
          opacity: 0.4 * fade * thickness)
      }
    }
  }

  /// Something that crosses at a steady speed and comes in again from the other side.
  private func drift(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living {
    var builder = self
    let shapes = (layer.layers ?? []).flatMap { builder.elements($0) }
    let across = stage.width / 390
    let margin = (layer.margin ?? 30) * stage.scale
    let from = -margin
    let span = stage.width + 2 * margin
    let rest = (layer.rest ?? 0.5) * stage.width
    let speed = (layer.speed ?? 2) * across
    let top = shapes.map(\.outline.bounds.y).min() ?? 0
    let bottom = shapes.map(\.outline.bounds.maxY).max() ?? 0
    let area = Box(x: 0, y: top - 1, width: stage.width, height: bottom - top + 2)
    return Living(moves: moves && !moment.locked, still: anchor, area: area) { seconds in
      let x = from + (speed * (seconds - anchor) + rest - from).wrapped(span)
      return shapes.map {
        var element = $0
        element.role = .living
        element.outline = element.outline.moved(x: x, y: 0)
        return element
      }
    }
  }

  /// Rain and snow. Both have stopped by the lock.
  private func fall(_ layer: WindowSpec.Layer, anchor: Double, moves: Bool) -> Living? {
    guard !moment.locked else { return nil }
    var dice = Dice(layer.seed ?? 0)
    let (width, height, k) = (stage.width, stage.height, stage.scale)
    let count = Double(layer.count ?? 100) * width / 390 * height / 844 * (1 - moment.last)
    let slant = layer.slant ?? 0
    let streak = layer.size.map { $0 * k }
    let sway = (layer.sway ?? 0) * k
    let speed = layer.speed ?? 20
    let ceiling = stage.clear ?? 0
    let drops = (0..<max(0, Int(count))).map { _ in
      (x: dice.between(-20, width + height * slant), y: dice.between(0, height), size: dice.roll())
    }
    let color = palette.named((layer.paint?.first ?? "white")[...])
    // Rain and snow are everywhere.
    let area = Box(x: 0, y: 0, width: width, height: height)
    return Living(moves: moves, still: anchor, area: area) { seconds in
      drops.map { drop in
        let y = (drop.y + speed * (seconds - anchor)).wrapped(height)
        let x = drop.x - slant * y + sway * sin((seconds + drop.y) * 2 * .pi / 9)
        // Fainter behind the words.
        let shade = y < ceiling ? 0.35 : 1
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
