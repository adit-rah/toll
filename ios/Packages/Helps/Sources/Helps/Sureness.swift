import Foundation
import Trials

/// How often a test that runs until it's clear is right, tried on made-up people: nights with heavy
/// tails, each a little like the one before, later weekends, some nights missing, and the days mixed
/// as `Trial` mixes them.
public struct Sureness: Sendable, Equatable {
  /// Out of `people`.
  public var helped = 0
  public var later = 0
  public var noDifference = 0
  public var noClearAnswer = 0
  public var people = 0

  private static let link = 0.2
  private static let weekendLater = 45.0
  private static let missing = 0.15

  /// `effect` is how many minutes sooner the change really brings sleep; `spread` is how much one
  /// person's nights differ.
  public static func of(
    effect: Double, spread: Double = 45, people: Int, seed: UInt64
  ) -> Sureness {
    var dice = Dice(seed: seed)
    var out = Sureness(people: people)
    for _ in 0..<people {
      let (samples, on) = nights(effect: effect, spread: spread, using: &dice)
      var verdict: Verdict?
      var days = Numbers.firstLook
      while verdict == nil, days <= Numbers.clearDays {
        let changed = on.prefix(days).count { $0 }
        verdict = ClearRule.look(samples, days: days, on: changed)
        days += Numbers.lookEvery
      }
      switch verdict?.kind {
      case .helped: out.helped += 1
      case .later: out.later += 1
      case .noBigDifference: out.noDifference += 1
      case .noClearAnswer, nil: out.noClearAnswer += 1
      }
    }
    return out
  }

  private static func nights(
    effect: Double, spread: Double, using dice: inout Dice
  ) -> ([ClearRule.Sample], [Bool]) {
    // From nought to 1, never 1.
    func part() -> Double { Double(dice.next() >> 11) * 0x1p-53 }
    func normal() -> Double {
      let a = 1 - part()
      let b = part()
      return (-2 * log(a)).squareRoot() * cos(2 * .pi * b)
    }
    /// Student's t with 5 degrees of freedom, scaled to a spread of 1.
    func heavy() -> Double {
      let top = normal()
      let under = (0..<5).reduce(0.0) { sum, _ in
        let one = normal()
        return sum + one * one
      }
      return top / (under / 5).squareRoot() / (5.0 / 3).squareRoot()
    }
    var on: [Bool] = []
    while on.count < Numbers.clearDays {
      var block = (0..<Numbers.block).map { $0 < Numbers.block / 2 }
      block.shuffle(using: &dice)
      on += block
    }
    let firstWeekday = Int(dice.next() % 7)
    var last = 0.0
    let samples = (0..<Numbers.clearDays).compactMap { day -> ClearRule.Sample? in
      let fresh = heavy()
      last = day == 0 ? fresh : link * last + (1 - link * link).squareRoot() * fresh
      let weekend = (day + firstWeekday) % 7 >= 5
      let asleep =
        690 + spread * last - (on[day] ? effect : 0) + (weekend ? weekendLater : 0)
      guard part() > missing else { return nil }
      return ClearRule.Sample(day: day, on: on[day], weekend: weekend, asleep: asleep)
    }
    return (samples, on)
  }
}
