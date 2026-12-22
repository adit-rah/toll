import Foundation

/// Tonight's stars answering a tilt of the phone (D169): the sky is behind the words, so it moves
/// a few points against them, the farthest layer most, as a view through a window does. It starts
/// from however the phone is held and settles back there once the phone is still.
/// `TonightNebula.moves` says when it may move at all.
public struct SkyTilt: Equatable, Sendable {
  /// How far the sky has moved, as a share of each layer's own reach: at most 1 long in any
  /// direction. Right and down are positive, as on screen.
  public private(set) var x = 0.0
  public private(set) var y = 0.0
  private var rest: Reading?

  /// Which way is down, from the phone: 1 for all of gravity toward its right edge (`right`) or
  /// out of its screen (`out`). Unlike roll and pitch, both stay steady with the phone upright.
  public struct Reading: Equatable, Sendable {
    public var right: Double
    public var out: Double

    public init(right: Double, out: Double) {
      self.right = right
      self.out = out
    }
  }

  public init() {}

  /// The next reading, `seconds` after the last. The first only says how the phone is held.
  public mutating func take(
    _ reading: Reading, after seconds: Double, config: TollConfig = .defaults
  ) {
    guard var rest else {
      rest = reading
      return
    }
    let sky = config.sky
    let settle = Self.share(of: seconds, over: sky.tonightTiltRestSeconds)
    rest.right += (reading.right - rest.right) * settle
    rest.out += (reading.out - rest.out) * settle
    self.rest = rest

    let right = (reading.right - rest.right) / max(0.01, sky.tonightTiltReach)
    let out = (reading.out - rest.out) / max(0.01, sky.tonightTiltReach)
    let length = (right * right + out * out).squareRoot()
    // Eases into its limit, so a large tilt never stops short against it.
    let eased = length > 0 ? tanh(length) / length : 0
    let follow = Self.share(of: seconds, over: sky.tonightTiltFollowSeconds)
    x += (-right * eased - x) * follow
    y += (-out * eased - y) * follow
  }

  /// How much of the way to a target is covered in `seconds`, whatever the sensor's rate.
  private static func share(of seconds: Double, over time: Double) -> Double {
    1 - exp(-max(0, seconds) / max(0.01, time))
  }
}
