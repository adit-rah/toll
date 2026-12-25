import Foundation
import Promises

/// How often the weekly review comes round: every Sunday, or the first Sunday of a month for someone
/// who asked for that or has let 3 go by. One answered Sunday ends the skipping.
enum Reviews {
  /// Sundays let go by, in a row, up to the one now.
  static func skipped(
    last: Night?, records: [NightRecord], review: Night, calendar: Calendar
  ) -> Int {
    let known = records.filter { $0.start != .cantTell }.map(\.night).sorted()
    guard known.count >= Numbers.firstReviewNights else { return 0 }
    let fifth = known[Numbers.firstReviewNights - 1]
    let first = fifth.adding(8 - fifth.weekday(in: calendar) % 7 - 1, in: calendar)
    // Before the first answer, the first Sunday that could have had one counts as the first missed.
    let since = last ?? first.adding(-7, in: calendar)
    return max(0, Clock.nights(from: since, to: review) / 7 - 1)
  }

  static func isDue(review: Night, last: Night?, skipped: Int, choseMonthly: Bool) -> Bool {
    guard last != review else { return false }
    let monthly = choseMonthly || skipped >= Numbers.skipsBeforeMonthly
    return !monthly || review.day <= 7
  }
}
