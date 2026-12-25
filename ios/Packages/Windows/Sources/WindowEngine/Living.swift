import Foundation

/// What moves in a window: one small thing, or a few that move together. Where it is depends only on the clock and the lock time, so the
/// same second always gives the same picture.
public struct Living: Sendable {
  /// False when it's standing still: there's nothing to redraw.
  public let moves: Bool
  /// Everywhere it can ever be, so only that much has to be redrawn.
  public let area: Box
  private let still: Double?
  private let draw: @Sendable (Double) -> [Element]

  init(moves: Bool, still: Double?, area: Box, draw: @escaping @Sendable (Double) -> [Element]) {
    self.moves = moves
    self.area = area
    self.still = still
    self.draw = draw
  }

  /// Two moving layers as one, the first underneath.
  static func both(_ under: Living?, _ over: Living?) -> Living? {
    guard let under else { return over }
    guard let over else { return under }
    let (a, b) = (under.area, over.area)
    let (x, y) = (min(a.x, b.x), min(a.y, b.y))
    let area = Box(x: x, y: y, width: max(a.maxX, b.maxX) - x, height: max(a.maxY, b.maxY) - y)
    return Living(moves: under.moves || over.moves, still: nil, area: area) {
      under.elements(at: $0) + over.elements(at: $0)
    }
  }

  /// Seconds since 1970. Standing still, every time gives the same answer.
  public func elements(at seconds: Double) -> [Element] { draw(moves ? seconds : still ?? seconds) }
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
    case .shimmer: return glint(layer, anchor: anchor, moves: moves)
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
}
