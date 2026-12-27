import Promises
import Trials

/// What a finished test can plainly say. Where it can say neither there's no answer, and nothing is
/// shown.
public enum TestAnswer: Sendable, Equatable {
  /// They fell asleep this many minutes sooner on the days of `side`.
  case helped(side: Trial.Side, minutes: Int, low: Int, high: Int)
  /// The whole range is inside the smallest difference that matters.
  case madeNoDifference(low: Int, high: Int)

  /// One in 50 either way, so ordinary days are beaten by chance about 1 time in 100.
  static let chance = 0.02
  private static let shuffles = 999

  public static func of(
    _ trial: Trial, results: Results, situation: Situation, using dice: inout Dice
  ) -> TestAnswer? {
    guard !Quiet.holds(situation), trial.ended == nil else { return nil }
    let answer = of(
      first: results.first.nights.map(\.time.minutesAfterNoon),
      second: results.second.nights.map(\.time.minutesAfterNoon), using: &dice)
    // Ordinary days winning says the change didn't help, which isn't one of the answers.
    if case .helped(.second, _, _, _) = answer, trial.pair.second == nil { return nil }
    return answer
  }

  /// Times of falling asleep, in minutes after noon. The app mixes the order of a test's days, so
  /// every other order was as likely: the nights are dealt again to see what chance alone does with
  /// their ranks, which one very odd night can't carry. The minutes are between the two middles, as
  /// `Results` has them.
  static func of(first: [Int], second: [Int], using dice: inout Dice) -> TestAnswer? {
    guard !first.isEmpty, !second.isEmpty else { return nil }
    let all = first + second
    // Twice the rank, so that equal times share a whole number.
    var ranks = all.map { time in 2 * all.count { $0 < time } + all.count { $0 == time } + 1 }
    /// Twice how far one side's ranks are above what chance expects. Below nought is earlier.
    func lean(_ ranks: [Int]) -> Int {
      ranks[..<first.count].reduce(0, +) - first.count * (all.count + 1)
    }
    let seen = lean(ranks)
    var chanceAlone: [Int] = []
    chanceAlone.reserveCapacity(shuffles)
    for _ in 0..<shuffles {
      ranks.shuffle(using: &dice)
      chanceAlone.append(abs(lean(ranks)))
    }
    chanceAlone.sort()
    let asBig = chanceAlone.count { $0 >= abs(seen) }
    let isPlain = Double(asBig + 1) / Double(shuffles + 1) < chance
    // The range is every shift of one side that the same rule wouldn't call plain.
    let edge = chanceAlone[Int(Double(shuffles) * (1 - chance))]
    let apart = first.flatMap { a in second.map { a - $0 } }.sorted()
    let k = min((apart.count + 1) / 2, max(1, (apart.count - edge) / 2 + 1))
    let difference = (middle(first) - middle(second)) / 2
    let low = min(apart[k - 1], difference)
    let high = max(apart[apart.count - k], difference)
    if isPlain, difference != 0, (difference < 0) == (seen < 0) {
      let side: Trial.Side = difference < 0 ? .first : .second
      let (from, to) = side == .first ? (-high, -low) : (low, high)
      return .helped(side: side, minutes: abs(difference), low: max(1, from), high: to)
    }
    // Too few nights to leave any order out gives no range to speak of.
    guard edge < apart.count, Double(max(abs(low), abs(high))) <= Ranking.matters else {
      return nil
    }
    return .madeNoDifference(low: low, high: high)
  }

  /// Twice the middle.
  private static func middle(_ times: [Int]) -> Int {
    let sorted = times.sorted()
    return sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]
  }
}
