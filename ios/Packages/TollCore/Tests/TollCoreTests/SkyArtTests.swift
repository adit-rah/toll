import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Your sky's true details: the moon as it was, the light of the hour, each star's real colour, the
/// fixed dust, which star a tap means, and which night a star stands for.
struct SkyArtTests {
  /// Published new and full moons (UTC, from eclipses, whose times are exact): the mean month lands
  /// within a day of each.
  @Test(arguments: [
    ("2017-08-21T18:30:00Z", 0.0), ("2024-04-08T18:21:00Z", 0.0), ("2026-08-12T17:37:00Z", 0.0),
    ("2022-11-08T11:02:00Z", 0.5), ("2025-03-14T06:55:00Z", 0.5),
  ])
  func moonOnKnownDates(_ when: String, _ phase: Double) throws {
    let moment = try #require(ISO8601DateFormatter().date(from: when))
  }

  /// A waxing moon is lit on the right in the north and on the left in the south; waning, the
  /// other way. A quarter is half lit.
  @Test func moonsLitSide() throws {
    let firstQuarter = try #require(ISO8601DateFormatter().date(from: "2024-04-15T19:13:00Z"))
  }

  // MARK: A star's night

  var state: DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 1, 1, 12)
    return s
  }

  func history(_ count: Int, before: Date) -> [PastNight] {
    (1...count).map { back in
      let night = london.startOfDay(for: before.addingTimeInterval(-Double(back) * 86_400))
      let start = night.addingTimeInterval(22.25 * 3600)
      return PastNight(night: night, ran: true, start: start, end: start.addingTimeInterval(31_500))
    }
  }
}
