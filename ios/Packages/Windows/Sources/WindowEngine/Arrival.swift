import Foundation

/// The two moments a window plays: apps locking, and daylight on the first look in the morning.
public enum Arrival: Sendable, Equatable {
  case set, rise

  /// How far along each part of the picture is, `t` of the way through: all from 0 to 1.
  public struct Frame: Equatable, Sendable {
    /// The picture from before.
    public var before: Double
    /// How far the light is from where it's shown, down behind the land.
    public var lightDown: Double
    public var light: Double
    /// Stars and the moon.
    public var stars: Double
    /// How far the new sky has come up from the horizon.
    public var sky: Double
    /// The new land.
    public var land: Double
  }

  /// Seconds.
  public var seconds: Double {
    switch self {
    case .set: Tuning.setSeconds
    case .rise: Tuning.riseSeconds
    }
  }

  public func frame(at t: Double) -> Frame {
    let t = t.clamped()
    switch self {
    // The light goes first, then the small lights, and the stars last.
    case .set:
      return Frame(
        before: 1 - t.ramp(from: 0.35, to: 0.7), lightDown: t.ramp(from: 0, to: 0.45),
        light: 1 - t.ramp(from: 0.2, to: 0.45), stars: t.ramp(from: 0.55, to: 1), sky: 1, land: 1)
    // The sky comes up from the horizon, and the light with it.
    case .rise:
      return Frame(
        before: 1, lightDown: 1 - t.ramp(from: 0.3, to: 1), light: t.ramp(from: 0.3, to: 0.6),
        stars: 1, sky: t.ramp(from: 0, to: 0.75), land: t.ramp(from: 0.2, to: 0.8))
    }
  }
}

/// A picture's shapes by how they move: each drawn over the one before.
public struct Depths: Sendable, Equatable {
  public var sky: [Element] = []
  public var stars: [Element] = []
  public var light: [Element] = []
  /// Land behind the light's own depth, such as far hills.
  public var far: [Element] = []

  public init(_ below: [Element]) {
    let first = below.firstIndex { $0.isLight }
    for (index, element) in below.enumerated() {
      if element.isLight {
        light.append(element)
      } else if let first, index > first {
        far.append(element)
      } else if element.role == .star || element.role == .moon {
        stars.append(element)
      } else {
        sky.append(element)
      }
    }
  }

  /// Points the light has to go down from where it is to be behind the horizon.
  public func drop(to horizon: Double) -> Double {
    guard let top = light.first(where: { $0.role == .light })?.outline.bounds.y else { return 0 }
    return max(0, horizon - top)
  }
}
