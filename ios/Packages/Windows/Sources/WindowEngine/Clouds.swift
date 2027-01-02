import Foundation

/// A cloud: drawn once, and from then on only moved.
public struct Cloud: Sendable, Equatable, Identifiable {
  public let id: Int
  /// Where it's drawn. It's moved across from there.
  public let box: Box
  public let drawn: [Element]
  /// How near it is, from 0 to 1. What's nearer also gives way more as the phone is tilted.
  public let near: Double
  let crossing: Crossing
  /// The moment it's shown at where nothing moves.
  let still: Double?

  /// How far from where it's drawn it is at `seconds` since 1970.
  public func x(at seconds: Double) -> Double { crossing.x(at: still ?? seconds) }

  public var moves: Bool { still == nil }

  func thinned(_ share: Double) -> Cloud {
    Cloud(
      id: id, box: box,
      drawn: drawn.map {
        var element = $0
        element.opacity *= share
        return element
      }, near: near, crossing: crossing, still: still)
  }

  public func elements(at seconds: Double) -> [Element] {
    let x = x(at: seconds)
    return drawn.map {
      var element = $0
      element.outline = element.outline.moved(x: x, y: 0)
      if let clip = element.clip {
        element.clip = Box(x: clip.x + x, y: clip.y, width: clip.width, height: clip.height)
      }
      return element
    }
  }
}

extension WindowSpec {
  /// The clouds of a view.
  struct Clouds: Decodable, Sendable {
    var seed: Int
    /// Points a second for the nearest. Less than zero goes to the left.
    var wind: Double
    /// From far to near: points over the land, how wide, and how heaped up from 0 to 1.
    var lanes: [[Double]]
    /// How strong they are at each time: eve, late, lock, day, dawn.
    var by: [Double]
    /// How much rain or snow they carry, from 0 to 1: darker than the sky and not lighter.
    var heavy: Double?
    /// The second of the wind they stand at where nothing moves, chosen by eye.
    var rest: Double
  }
}

extension Builder {
  /// The clouds, the farthest first. They never make the words over them harder to read, wherever they are.
  /// `sky` is what's behind them and `ink` what the words are written in.
  func clouds(_ sky: [Element], words: [Box], ink: Tint, moves: Bool, seed: Int) -> [Cloud] {
    guard let clouds = spec.clouds, !oneColor else { return [] }
    let strength = zip(Time.allCases, clouds.by).reduce(0) { $0 + moment[$1.0] * $1.1 }
    guard strength > 0.01 else { return [] }
    let moves = moves && !moment.locked
    var out: [[Cloud]] = []
    for (number, lane) in clouds.lanes.enumerated() {
      // The later, the less moves: the quick ones near by thin away first.
      let near = Crossing.near(lane[0])
      let late = 1 - (moment[.late] + moment[.lock]) * near * Tuning.nearGoesLate
      out.append(
        self.lane(
          number, lane, clouds, strength: strength * late, moves: moves, seed: moves ? seed : 0))
    }
    let points = Words.points(words, over: horizon)
    let under = zip(points.map(\.y), Words.behind(sky, points)).map { (y: $0, tint: $1) }
    return Self.readable(out, under, ink).flatMap { $0 }
  }

  /// A cloud may be anywhere on its way, so each lane is looked at as if it stood behind every word it
  /// passes, alone and with the others. The lanes that pass words are faint, and thinned until all of those
  /// read.
  private static func readable(
    _ lanes: [[Cloud]], _ under: [(y: Double, tint: Tint)], _ ink: Tint
  ) -> [[Cloud]] {
    let veils = lanes.map { $0.map(Veil.init) }
    let passed = under.compactMap { at in
      let over = veils.map { $0.filter { at.y > $0.top && at.y < $0.bottom } }.filter {
        !$0.isEmpty
      }
      // Where the sky alone reads less well than this, a cloud takes nothing more from it.
      let least = min(Tuning.contrast + 0.1, ink.contrast(with: at.tint)) - 0.001
      return over.isEmpty ? nil : (y: at.y, tint: at.tint, over: over, least: least)
    }
    func reads(_ share: Double) -> Bool {
      passed.allSatisfy { at in
        var all = at.tint
        for lane in at.over {
          for veil in lane
          where ink.contrast(with: veil.over(at.tint, y: at.y, share)) < at.least { return false }
          all =
            lane.map { $0.over(all, y: at.y, share) }
            .min { ink.contrast(with: $0) < ink.contrast(with: $1) } ?? all
        }
        return at.over.count < 2 || ink.contrast(with: all) >= at.least
      }
    }
    var share = passed.isEmpty ? 1 : Tuning.cloudBehindWords
    while share > 0, !reads(share) { share = max(0, share - 0.1) }
    guard share < 1 else { return lanes }
    return zip(lanes, veils).map { lane, veils in
      let passes = veils.contains { veil in under.contains { $0.y > veil.top && $0.y < veil.bottom }
      }
      return passes ? lane.map { $0.thinned(share) } : lane
    }
  }

  private func lane(
    _ number: Int, _ lane: [Double], _ clouds: WindowSpec.Clouds, strength: Double, moves: Bool,
    seed: Int
  ) -> [Cloud] {
    let near = Crossing.near(lane[0])
    let widest = lane[1] * k
    // Two to a lane, and always the same sky between them. With two in the longest loop one of a lane is
    // in sight most of the time.
    let count = max(2, Int((stage.width / (widest + Tuning.cloudGap * k)).rounded(.up)))
    let loop = max(stage.width + widest, Double(count) * (widest + Tuning.cloudGap * k))
    let base = horizon - lane[0] * k
    return (0..<count).map { i in
      var dice = Chances(clouds.seed * 97 + number * 11 + i)
      let width = widest * dice.between(0.72, 1)
      let start =
        loop * ((Double(i) + dice.between(-0.08, 0.08)) / Double(count) + chance(seed, number))
      return Cloud(
        id: number * 10 + i,
        box: Box(x: 0, y: base - width * 0.5, width: width, height: width * 0.5 + 1),
        drawn: drawn(width: width, base: base, near: near, heaped: lane[2], strength, &dice),
        near: near,
        crossing: Crossing(
          speed: clouds.wind * near * k, loop: loop, start: start, from: -widest),
        still: moves ? nil : clouds.rest)
    }
  }

  private func drawn(
    width: Double, base: Double, near: Double, heaped: Double, _ strength: Double,
    _ dice: inout Chances
  ) -> [Element] {
    let high = width * (0.13 + 0.20 * heaped) * dice.between(0.8, 1.15)
    let air = palette.skyTint(base / horizon)
    let day = moment.daylight
    // By day it's white over a little shade. In the evening it has the sunset's colors, and a cloud high
    // up is already in the dusk. The farther off, the more of the air's own color.
    let sunset = palette.sky[3].mixed(palette.sky[2], 0.25 + 0.5 * near)
    let haze = Tuning.cloudHaze * (1 - near)
    let lit = sunset.mixed(.white, 0.92 * day)
      .mixed(palette.sky[1].mixed(palette.mid, 0.5), spec.clouds?.heavy ?? 0).mixed(air, haze)
    let shade = palette.sky[2].mixed(palette.sky[1], 0.4 * near).mixed(air, 0.35 + haze)
    func piece(_ steps: [Step], _ tint: Tint, _ under: Tint, _ most: Double) -> Element {
      let box = Outline.path(steps).bounds
      let top = box.y
      // It thins away to nothing at its base, which is flat.
      let end = ((base - top) / box.height).clamped()
      var element = Element(
        .cloud, .path(steps),
        .vertical([
          Stop(0, tint, most), Stop(end * 0.45, tint.mixed(under, 0.45), most * 0.86),
          Stop(end * 0.98, under, 0), Stop(1, under, 0),
        ]), opacity: strength)
      element.clip = Box(x: -4, y: top - 2, width: width + 8, height: base - top + 2)
      return element
    }
    if heaped < 0.3 {
      let steps = CloudShape.streaks(x: 0, base: base, width: width, high: high, &dice)
      return [piece(steps, lit, shade, Tuning.cloudFar)]
    }
    let most = Tuning.cloudMiddle + (Tuning.cloudNear - Tuning.cloudMiddle) * near
    let back = CloudShape.heaps(x: 0, base: base, width: width, high: high, &dice)
    let side = dice.between(0.02, 0.44)
    let front = CloudShape.heaps(
      x: width * side, base: base, width: width * dice.between(0.44, 0.56),
      high: high * dice.between(0.44, 0.62), &dice)
    return [
      piece(back, lit, shade, most),
      piece(front, lit.mixed(.white, 0.25 * day), shade, most * 0.6),
    ]
  }
}

/// What a cloud puts between the sky and the words at each height, wherever along its way it is.
private struct Veil {
  let pieces: [(top: Double, height: Double, stops: [Stop], opacity: Double)]
  let top: Double
  let bottom: Double

  init(_ cloud: Cloud) {
    pieces = cloud.drawn.compactMap {
      guard case .vertical(let stops) = $0.paint else { return nil }
      let box = $0.outline.bounds
      return (box.y, max(0.001, box.height), stops, $0.opacity)
    }
    top = pieces.map(\.top).min() ?? 0
    bottom = pieces.map { $0.top + $0.height }.max() ?? 0
  }

  func over(_ under: Tint, y: Double, _ share: Double) -> Tint {
    pieces.reduce(under) { under, piece in
      let at = (y - piece.top) / piece.height
      guard (0...1).contains(at) else { return under }
      let i = max(1, piece.stops.firstIndex { $0.at >= at } ?? piece.stops.count - 1)
      let (a, b) = (piece.stops[i - 1], piece.stops[i])
      let t = ((at - a.at) / max(0.0001, b.at - a.at)).clamped()
      return under.mixed(
        a.tint.mixed(b.tint, t),
        (a.opacity + (b.opacity - a.opacity) * t) * piece.opacity * share)
    }
  }
}
