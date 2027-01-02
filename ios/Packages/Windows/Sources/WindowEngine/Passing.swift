import Foundation

/// What now and then crosses the sky: a crow, two gulls, a few geese, the light of a plane far off. Minutes
/// pass between two, and when one comes is from the clock and a seed.
public struct Passing: Sendable, Identifiable {
  enum Kind: String, Decodable, Sendable { case crow, gulls, geese, plane }

  /// How a kind flies. Sizes are in points, and a bird's is the length of its body.
  struct Way {
    var shape: BirdShape?
    var size: Double
    var speed: Double
    /// Beats a second, and the seconds of beating and gliding together.
    var beats = 0.0
    var round = 4.0
    /// The share of it spent gliding.
    var glides = 0.0
    /// Where the others are from the first, in bodies behind and over it.
    var others: [Point] = []
  }

  let kind: Kind
  public var id: String { kind.rawValue }
  /// Where the first one flies, from the top.
  let height: Double
  let tint: Tint
  let strength: Double
  /// Nothing small goes behind the words: none of it at the first, all of it at the second.
  let quiet: (none: Double, all: Double)?
  let width: Double
  let scale: Double
  let seed: Int

  private var way: Way { Self.way(kind) }
  private var margin: Double { 60 * scale }
  /// How long one crossing takes, whole.
  private var lasts: Double { (width + 2 * margin) / (way.speed * scale) }

  /// How often it has to be drawn while it's in sight. A light far off barely moves.
  public var framesPerSecond: Double {
    kind == .plane ? Tuning.framesPerSecond : Tuning.birdFrames
  }

  static func way(_ kind: Kind) -> Way {
    switch kind {
    case .crow: Way(shape: .crow, size: 12, speed: 31, beats: 3.1, round: 4.2, glides: 0.30)
    case .gulls:
      Way(
        shape: .gull, size: 10, speed: 18, beats: 1.7, round: 7, glides: 0.62,
        others: [Point(3.6, -1.7)])
    case .geese:
      Way(
        shape: .goose, size: 6.4, speed: 15, beats: 2.7, round: 9, glides: 0,
        others: [Point(2.0, 0.9), Point(2.3, -0.8), Point(4.1, 1.9), Point(6.2, 2.7)])
    case .plane: Way(shape: nil, size: 1, speed: 6)
    }
  }

  private struct Crossing {
    let turn: Int
    let begins: Double
    let goesLeft: Bool
  }

  /// One comes in each turn of the clock, near the middle and at a second of its own, so minutes pass
  /// between two.
  private func crossing(_ turn: Int) -> Crossing {
    let long = max(Tuning.birdTurn, lasts * 1.5)
    let free = long - lasts
    return Crossing(
      turn: turn, begins: Double(turn) * long + free * (0.25 + 0.5 * chance(seed, turn)),
      goesLeft: chance(seed &+ 1, turn) < 0.5)
  }

  private func crossing(at seconds: Double) -> Crossing {
    crossing(Int((seconds / max(Tuning.birdTurn, lasts * 1.5)).rounded(.down)))
  }

  /// Whether one is in sight.
  public func isOut(at seconds: Double) -> Bool {
    let now = crossing(at: seconds)
    return seconds >= now.begins && seconds < now.begins + lasts
  }

  /// When the next one comes, for whoever sleeps until then.
  public func comes(after seconds: Double) -> Double {
    let now = crossing(at: seconds)
    return now.begins > seconds ? now.begins : crossing(now.turn + 1).begins
  }

  /// Room for all of them, round where the first one is. Nil while there's none.
  public func box(at seconds: Double) -> Box? {
    guard let at = first(at: seconds) else { return nil }
    let (reach, tall) = kind == .plane ? (5.0, 5.0) : (way.size * 9, way.size * 5)
    return Box(
      x: at.place.x - reach * scale, y: at.place.y - tall * scale, width: reach * 2 * scale,
      height: tall * 2 * scale)
  }

  private func first(at seconds: Double) -> (place: Point, now: Crossing)? {
    let now = crossing(at: seconds)
    let since = seconds - now.begins
    guard since >= 0, since < lasts else { return nil }
    let gone = since * way.speed * scale - margin
    // Each time a little higher or lower, and it rises or sinks a little on its way.
    let level = (chance(seed &+ 2, now.turn) - 0.5) * 26 * scale
    let slope = (chance(seed &+ 3, now.turn) - 0.5) * 0.06 * (gone - width / 2)
    let y = height + level + (kind == .plane ? slope * 0.4 : slope)
    return (Point(now.goesLeft ? width - gone : gone, y), now)
  }

  public func elements(at seconds: Double) -> [Element] {
    guard let (at, now) = first(at: seconds) else { return [] }
    let shade = quiet.map { at.y.ramp(from: $0.none, to: $0.all) } ?? 1
    guard shade > 0 else { return [] }
    guard let shape = way.shape else { return light(at, seconds, shade) }
    return ([Point(0, 0)] + way.others).enumerated().flatMap { i, other in
      bird(shape, other, number: i, at, now, seconds, shade)
    }
  }

  private func bird(
    _ shape: BirdShape, _ other: Point, number: Int, _ at: Point, _ now: Crossing,
    _ seconds: Double, _ shade: Double
  ) -> [Element] {
    let size = way.size * scale
    let own = chance(seed &+ 7 &+ number, now.turn)
    let time = seconds - now.begins + own * 20
    // It beats, lets the wings rest, and beats again, and loses a little height while it glides.
    let round = (time / way.round).wrapped(1)
    let rests = way.glides * (0.8 + 0.4 * own)
    let strong =
      rests == 0
      ? 1 : 1 - round.ramp(from: 0, to: 0.07) * (1 - round.ramp(from: rests, to: rests + 0.09))
    let beat = (time * way.beats * (0.96 + 0.08 * own)).wrapped(1)
    let bob = 0.10 * strong * sin(2 * .pi * beat) + 0.35 * cos(2 * .pi * (round - rests / 2))
    let side = now.goesLeft ? -1.0 : 1
    let x = at.x - side * other.x * size
    let y = at.y + other.y * size + bob * size * (way.glides > 0 ? 1 : 0.4)
    return shape.parts(turn: beat, strong: strong, size: size).map {
      Element(
        .bird, Outline.path($0).changed { Point(x + side * $0.x, y + $0.y) }, .solid(tint),
        opacity: strength * shade)
    }
  }

  /// A steady light that swells a little over and over.
  private func light(_ at: Point, _ seconds: Double, _ shade: Double) -> [Element] {
    let pulse = pow(0.5 + 0.5 * cos(seconds * 2 * .pi / 1.8), 3)
    let dot = { (r: Double, strong: Double) in
      Element(
        .bird, .ellipse(Box(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
        .radial([
          Stop(0, tint, 1), Stop(0.4, tint, 0.8), Stop(1, tint, 0),
        ]), opacity: strong * strength * shade)
    }
    return [dot(1.5 * scale, 0.9), dot(4 * scale, 0.35 * pulse)]
  }
}

extension WindowSpec {
  /// What crosses a view's sky now and then.
  struct Passes: Decodable, Sendable {
    var kind: Passing.Kind
    /// How many points over the land it flies.
    var up: Double
    /// How strong it is at each time: eve, late, lock, day, dawn.
    var by: [Double]
  }
}

extension Builder {
  /// Nothing where nothing moves: a bird that hangs in the air is no bird.
  func passing(moves: Bool, seed: Int) -> [Passing] {
    guard moves, !moment.locked, !oneColor else { return [] }
    return (spec.passing ?? []).enumerated().compactMap { i, pass in
      let strength = zip(Time.allCases, pass.by).reduce(0) { $0 + moment[$1.0] * $1.1 }
      guard strength > 0.01 else { return nil }
      let height = horizon - pass.up * k
      let way = Passing.way(pass.kind)
      // A dark shape against the sky, and the smaller it is the more air there is between.
      let air = palette.skyTint(height / horizon)
      let far = way.shape == nil ? 0 : (1 - way.size / 16).clamped() * 0.6
      let quiet = wordsEnd ?? (stage.isPage ? Tuning.skyTop : nil)
      return Passing(
        kind: pass.kind, height: height,
        tint: way.shape == nil ? Tint("#fff4e0") : palette.near.mixed(air, far),
        strength: strength,
        quiet: quiet.map { ($0 + Tuning.birdClear, $0 + Tuning.birdClear + Tuning.quietEdge) },
        width: stage.width, scale: k, seed: seed &+ i * 101)
    }
  }
}
