import Foundation
import Promises
import Testing

@testable import LockRules

/// Locked in London from 10:30 pm to 7 am, and then the iPhone shows another place's time. The lock ends at the
/// moment it said, and the next one goes by the clock of where they are.
struct OtherZoneTests {
  static let london = "Europe/London"

  static func locked(_ month: Int, _ day: Int, in zone: String = london) throws -> Lived {
    let lived = Lived(zone)
    try lived.go(day, 14, month: month)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7)))))
    lived.use(to: try lived.date(day, 23, month: month))
    #expect(lived.isShut)
    return lived
  }
  static func move(_ lived: Lived, to zone: String) throws {
    lived.calendar.timeZone = try #require(TimeZone(identifier: zone))
    lived.ask(nil)
  }

  /// Seven in the morning is another moment there, by an hour, by nine, or by one less where the clocks change in
  /// that same night.
  @Test(
    arguments: [
      (11, 17, london, "Asia/Tokyo"), (11, 17, london, "Europe/Paris"),
      (11, 17, london, "America/New_York"), (10, 24, london, "Asia/Tokyo"),
      (10, 24, london, "Europe/Paris"), (10, 31, "America/New_York", london),
      (3, 28, "Asia/Tokyo", london),
    ], [false, true])
  func itEndsWhenItSaid(_ trip: (Int, Int, String, String), isBackAgain: Bool) throws {
    let (month, day, from, to) = trip
    let lived = try Self.locked(month, day, in: from)
    let end = try #require(lived.status.span?.unlock)
    #expect(TimeOfDay(end, in: lived.calendar) == .init(7))
    try Self.move(lived, to: to)
    lived.use(to: lived.now + 3600)
    #expect(lived.status.span?.unlock == end)
    if isBackAgain { try Self.move(lived, to: from) }
    lived.use(to: end - 60)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: end)
    #expect(!lived.isShut)
    // The evening after goes by the clock of where they are.
    while TimeOfDay(lived.now, in: lived.calendar) != .init(21) { lived.use(to: lived.now + 60) }
    #expect(!lived.isShut)
    while TimeOfDay(lived.now, in: lived.calendar) != .init(22, 30) {
      lived.use(to: lived.now + 60)
    }
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// In New York it's 3 am then, in the middle of a night that began before the one in London was over.
  @Test func aNightThatIsOverDoesntLockAgainFurtherWest() throws {
    let lived = try Self.locked(11, 17)
    try Self.move(lived, to: "Asia/Tokyo")
    let end = try #require(lived.status.span?.unlock)
    lived.use(to: end + 3600)
    #expect(!lived.isShut)
    try Self.move(lived, to: "America/New_York")
    lived.use(to: end + 4 * 3600)
    #expect(!lived.isShut)
  }

  /// Asleep from 8 am to 4 pm, and in Tokyo by 9.
  @Test func sleepByDayTravelsToo() throws {
    let lived = Lived(Self.london)
    try lived.go(16, 18, month: 11)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(8), unlock: .init(16)))))
    lived.use(to: try lived.date(17, 9, month: 11))
    let end = try lived.date(17, 16, month: 11)
    try Self.move(lived, to: "Asia/Tokyo")
    lived.use(to: end - 60)
    #expect(lived.isShut)
    lived.use(to: end)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(18, 7, 59, month: 11))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(18, 8, month: 11))
    #expect(lived.isShut)
    #expect(lived.status.span?.unlock == (try lived.date(18, 16, month: 11)))
  }
}
