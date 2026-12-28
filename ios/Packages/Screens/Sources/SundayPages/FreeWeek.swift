import Foundation
import Promises
import Words

/// The seven evenings before a review's Sunday, and the seven before those. Nothing is said of a week
/// with an evening missing: a total would be short, and nobody could tell.
struct FreeWeek {
  struct Evening {
    let night: Night
    let minutes: Int
  }

  let evenings: [Evening]
  /// Nil unless all of the week before is known too.
  let before: [Int]?

  init?(_ known: [FreeMinutes], review: Night, calendar: Calendar) {
    func week(from start: Int) -> [Evening]? {
      let found = (start..<start + 7).compactMap { back -> Evening? in
        let night = review.adding(back, in: calendar)
        return known.first { $0.night == night }.map { .init(night: night, minutes: $0.minutes) }
      }
      return found.count == 7 ? found : nil
    }
    guard let evenings = week(from: -7), evenings.contains(where: { $0.minutes > 0 }) else {
      return nil
    }
    self.evenings = evenings
    before = week(from: -14)?.map(\.minutes)
  }

  var total: Int { evenings.reduce(0) { $0 + $1.minutes } }
  var more: Int? { before.map { total - $0.reduce(0, +) } }

  /// The two days that brought most of what's more than last week, in the week's order.
  var mostly: [Int] {
    guard let before, let more, more > 0 else { return [] }
    let gains = evenings.indices.map { ($0, evenings[$0].minutes - before[$0]) }
      .filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(2)
    guard gains.count == 2, gains.reduce(0, { $0 + $1.1 }) * 2 > more else { return [] }
    return gains.map(\.0).sorted()
  }

  /// The bars that stand out: the days named, or else the longest.
  var standOut: [Int] {
    if !mostly.isEmpty { return mostly }
    return evenings.indices.max { evenings[$0].minutes < evenings[$1].minutes }.map { [$0] } ?? []
  }
}
