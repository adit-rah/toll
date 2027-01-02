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
    case .smoke: return smoke(layer, moves: moves)
    case .drift: return drift(layer, anchor: anchor, moves: moves)
    case .fall: return fall(layer, anchor: anchor, moves: moves)
    case .shimmer: return glint(layer, anchor: anchor, moves: moves)
    default: return nil
    }
  }

  /// Small soft puffs, each on its own way up and a little unlike the one before, so that it billows. It
  /// climbs quickly and bends over as the wind takes it, the same wind the clouds go by.
  private func smoke(_ layer: WindowSpec.Layer, moves: Bool) -> Living? {
    guard !moment.locked, case .move(let chimney)? = text.steps("M \(layer.at ?? "0 0 0")").first,
      chimney.y < stage.height - 30 * k
    else { return nil }
    // It thins away before the lock and doesn't pop.
    let thickness = 1 - moment.last.ramp(from: 0.5, to: 0.95)
    let color = palette.named((layer.paint?.first ?? "white")[...])
    let k = k
    let side = (spec.clouds?.wind ?? 1) < 0 ? -1.0 : 1
    let (lean, rise, r) = (Tuning.smokeLean * k, Tuning.smokeRise * k, Tuning.smokePuff * k)
    // Where a puff can be and how large, at each share of its way.
    let size = { @Sendable (p: Double, roll: Double) in r * (0.2 + (0.8 + 0.3 * roll) * pow(p, 0.8))
    }
    let ways = stride(from: 0.0, through: 1, by: 0.05).map { p in
      (bends: lean * pow(p, 1.5), climbs: rise * pow(p, 0.95), size: size(p, 1))
    }
    let back = ways.map { $0.size - $0.bends * 0.55 }.max() ?? r
    let out = ways.map { $0.bends * 1.45 + $0.size }.max() ?? r
    let (top, low) = (
      ways.map { $0.climbs + $0.size }.max() ?? rise,
      ways.map { $0.size - $0.climbs * 0.9 }.max() ?? r
    )
    let area = Box(
      x: chimney.x - (side > 0 ? back : out), y: chimney.y - top, width: back + out,
      height: top + low)
    return Living(moves: moves, still: 0, area: area) { seconds in
      let each = Tuning.smokeSeconds / Double(Tuning.smokePuffs)
      let newest = (seconds / each).rounded(.down)
      return (0..<Tuning.smokePuffs).map { i in
        let born = newest - Double(i)
        let p = ((seconds - born * each) / Tuning.smokeSeconds).clamped()
        let roll = { chance(Int(born), $0) }
        // Gusts last a few puffs, so the whole of it sways and no two stretches are alike.
        let gust = 1 + 0.32 * sin(born * 0.52) + 0.24 * (roll(1) - 0.5)
        let strong = 0.55 + 0.45 * sin(born * 0.9 + 1) * sin(born * 0.31) + 0.3 * (roll(2) - 0.5)
        let size = size(p, roll(3))
        let x = chimney.x + side * lean * gust * pow(p, 1.5)
        let y = chimney.y - rise * (0.9 + 0.1 * roll(4)) * pow(p, 0.95)
        let fade = p.ramp(from: 0, to: 0.08) * pow(1 - p, 1.15)
        return Element(
          .living, .ellipse(Box(x: x - size, y: y - size, width: size * 2, height: size * 2)),
          .radial([Stop(0, color, 0.9), Stop(0.5, color, 0.5), Stop(1, color, 0)]),
          opacity: Tuning.smokeStrength * strong.clamped(0.25, 1) * fade * thickness)
      }
    }
  }
}
