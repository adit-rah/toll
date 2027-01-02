import Foundation

/// The one way anything crosses a view's sky: in at one side, steadily, out at the other. Where it is
/// comes from the clock alone, so it's in the same place on the next page and after coming back.
///
/// Clouds hang in one layer over the land, and the eye is under it. So what stands high in the picture is
/// near, and what stands low is far off: it's smaller, slower, paler and flatter, all by the same share.
struct Crossing: Sendable, Equatable {
  /// Points a second. Less than zero goes to the left.
  var speed: Double
  /// How far it goes before it comes in again. Longer than the view is wide, so that's never seen.
  var loop: Double
  /// How far along it is at 0 seconds.
  var start: Double
  /// Where the way begins: out of sight on the left.
  var from: Double

  func x(at seconds: Double) -> Double { from + (start + speed * seconds).wrapped(loop) }

  /// How near something this many points over the land is, from 0 to 1.
  static func near(_ height: Double) -> Double { (height / Tuning.nearHeight).clamped() }
}

/// A number from 0 to 1 that looks like chance and is always the same for the same place and turn.
func chance(_ seed: Int, _ turn: Int) -> Double {
  var z = UInt64(bitPattern: Int64(seed)) &* 0x9e37_79b9_7f4a_7c15
  z = (z ^ UInt64(bitPattern: Int64(turn))) &+ 0x9e37_79b9_7f4a_7c15
  z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
  z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
  return Double((z ^ (z >> 31)) >> 11) / 9_007_199_254_740_992
}

/// Chance, one after the other, for what's drawn again and again: `Dice` takes long to begin.
struct Chances {
  let seed: Int
  private var turn = 0

  init(_ seed: Int) { self.seed = seed }

  mutating func roll() -> Double {
    turn += 1
    return chance(seed, turn)
  }

  mutating func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * roll() }
}
