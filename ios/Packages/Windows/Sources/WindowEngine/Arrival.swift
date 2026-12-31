import Foundation

/// The only two times the light moves so someone can see it: it goes down as apps are locked by
/// hand, and it comes up on the first look in the morning.
public enum Arrival: Sendable, Equatable {
  case set, rise

  /// How far along each part of the picture is, from 0 to 1.
  public struct Frame: Equatable, Sendable {
    /// How far down the light is from where the clock has it, to all of it behind the land.
    public var lightDown: Double
    /// The colors, the land and the air of after.
    public var after: Double
    /// Stars and the moon.
    public var stars: Double
  }

  /// Seconds. A fade is for someone who has asked for less motion.
  public func seconds(fades: Bool) -> Double {
    switch self {
    case _ where fades: Tuning.fadeSeconds
    case .set: Tuning.setSeconds
    case .rise: Tuning.riseSeconds
    }
  }

  /// `t` of the way through. Where the words over it turned from dark to light or back, the sky does
  /// so at once.
  public func frame(at t: Double, fades: Bool, wordsTurn: Bool) -> Frame {
    let t = t.clamped()
    switch self {
    case _ where fades: return Frame(lightDown: 0, after: t, stars: t)
    // The warm air stays a while after the light has gone, and the stars come last.
    case .set:
      return Frame(
        lightDown: t.ramp(from: 0, to: 0.33),
        after: wordsTurn ? t.ramp(from: 0, to: 0.1) : t.ramp(from: 0.4, to: 0.8),
        stars: t.ramp(from: 0.65, to: 1))
    case .rise:
      return Frame(
        lightDown: 1 - t.ramp(from: 0.1, to: 1),
        after: t.ramp(from: 0, to: wordsTurn ? 0.15 : 0.6), stars: 1)
    }
  }
}

/// What's behind the near land, by how it moves: each drawn over the one before.
public struct Depths: Sendable, Equatable {
  public var sky: [Element]
  /// And the moon.
  public var stars: [Element]
  public var light: [Element]
  /// Land the light goes down behind.
  public var far: [Element]

  public init(_ below: [Element]) {
    let isStar = { (element: Element) in element.role == .star || element.role == .moon }
    sky = below.filter { $0.depth == .sky && !isStar($0) }
    stars = below.filter { $0.depth == .sky && isStar($0) }
    light = below.filter { $0.depth == .light }
    far = below.filter { $0.depth == .land }
  }

  /// Points the light has to go down from where it is to be behind the land.
  public func drop(to allGone: Double) -> Double {
    guard let top = light.first(where: { $0.role == .light })?.outline.bounds.y else { return 0 }
    return max(0, allGone - top)
  }
}
