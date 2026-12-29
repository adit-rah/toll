import Foundation
import Promises
import Words

/// The seven evenings before a review's Sunday. An evening nobody wrote down is left empty, never
/// counted as one with none, and two weeks are compared only over the same days of both.
struct FreeWeek {
  struct Evening {
    let night: Night
    let minutes: Int?
    let well: Bool?
  }

  private static let enough = 5

  let evenings: [Evening]
  /// Nil unless the week before is known on just the same days.
  let before: [Int?]?

  init?(_ known: [FreeMinutes], review: Night, calendar: Calendar) {
    func week(from start: Int) -> [Evening] {
      (start..<start + 7).map { back in
        let night = review.adding(back, in: calendar)
        let found = known.first { $0.night == night }
        return Evening(night: night, minutes: found?.minutes, well: found?.well)
      }
    }
    let evenings = week(from: -7)
    let minutes = evenings.compactMap(\.minutes)
    guard minutes.count >= Self.enough, minutes.contains(where: { $0 > 0 }) else { return nil }
    self.evenings = evenings
    let last = week(from: -14).map(\.minutes)
    before = zip(last, evenings).allSatisfy { ($0 == nil) == ($1.minutes == nil) } ? last : nil
  }

  var total: Int { evenings.compactMap(\.minutes).reduce(0, +) }
  var more: Int? { before.map { total - $0.compactMap(\.self).reduce(0, +) } }

  /// How many were well spent, of those they answered about. Nil when they answered about none.
  var wellSpent: (well: Int, of: Int)? {
    let answers = evenings.compactMap(\.well)
    return answers.isEmpty ? nil : (answers.count { $0 }, answers.count)
  }

  /// The two days that brought most of what's more than last week, in the week's order.
  var mostly: [Int] {
    guard let before, let more, more > 0 else { return [] }
    let gains = evenings.indices.compactMap { index -> (Int, Int)? in
      guard let now = evenings[index].minutes, let then = before[index], now > then else {
        return nil
      }
      return (index, now - then)
    }
    .sorted { $0.1 > $1.1 }.prefix(2)
    guard gains.count == 2, gains.reduce(0, { $0 + $1.1 }) * 2 > more else { return [] }
    return gains.map(\.0).sorted()
  }

  /// The bars that stand out: the days named, or else the longest.
  var standOut: [Int] {
    if !mostly.isEmpty { return mostly }
    let longest = evenings.indices.max {
      evenings[$0].minutes ?? -1 < evenings[$1].minutes ?? -1
    }
    return longest.map { [$0] } ?? []
  }
}
