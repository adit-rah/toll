import Foundation

/// How sure a test of some length is, tried on made-up people: days of each kind in a mixed order,
/// as `Trial` deals them, every night recorded and each night its own.
public struct Sureness: Sendable, Equatable {
  /// Out of `people`.
  public var helped = 0
  public var noDifference = 0
  public var people = 0

  /// `effect` is how many minutes sooner the change really brings sleep; `spread` is how much one
  /// person's nights differ.
  public static func of(
    days: Int, effect: Double, spread: Double = 45, people: Int, seed: UInt64
  ) -> Sureness {
    var dice = Dice(seed: seed)
    var out = Sureness(people: people)
    for _ in 0..<people {
      // From nought to 1, never 1.
      func part() -> Double { Double(dice.next() >> 11) * 0x1p-53 }
      func night(_ gain: Double) -> Int {
        let a = 1 - part()
        let b = part()
        return Int((690 - gain + spread * (-2 * log(a)).squareRoot() * cos(2 * .pi * b)).rounded())
      }
      let first = (0..<days / 2).map { _ in night(effect) }
      let second = (0..<days / 2).map { _ in night(0) }
      switch TestAnswer.of(first: first, second: second, using: &dice) {
      // Only the side that's tried counts: ordinary days winning is never said.
      case .helped(.first, _, _, _): out.helped += 1
      case .madeNoDifference: out.noDifference += 1
      default: break
      }
    }
    return out
  }
}
