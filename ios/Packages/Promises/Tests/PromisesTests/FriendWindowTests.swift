import Foundation
import Promises
import Testing

@Suite struct FriendWindowTests {
  private let look = WindowLook(window: .openSea, shape: .arch, frame: .white)

  /// A clock time on 15 December 2026, by the clock in `zone`.
  private func seen(
    _ clock: TimeOfDay, zone: String = "Europe/London", shares: Bool = true,
    out: TimeOfDay? = nil, goodnight: Night? = nil, mine: String = "Europe/London"
  ) throws -> FriendWindow {
    var there = Calendar(identifier: .gregorian)
    there.timeZone = try #require(TimeZone(identifier: zone))
    let now = try #require(
      there.date(
        from: DateComponents(
          year: 2026, month: 12, day: 15, hour: clock.hour, minute: clock.minute)))
    var calendar = there
    calendar.timeZone = try #require(TimeZone(identifier: mine))
    return .seen(
      look: look, timeZone: shares ? zone : nil, goesOutAt: out, saidGoodnight: goodnight,
      at: now, calendar: calendar)
  }

  @Test func theHourIsByTheirClock() throws {
    let hours = try [TimeOfDay(5, 59), TimeOfDay(6), TimeOfDay(11), TimeOfDay(18), TimeOfDay(0)]
      .map { try seen($0, zone: "Asia/Tokyo").hour }
    #expect(hours == [.night, .morning, .day, .evening, .night])
    // Not shared: by this phone's, which here is 9 hours behind.
    #expect(try seen(TimeOfDay(23), zone: "Asia/Tokyo", shares: false).hour == .day)
  }

  /// By day it's on whatever anyone said, so it never says that someone is up.
  @Test func onlyAnEveningCanPutTheLightOut() throws {
    let night = Night(year: 2026, month: 12, day: 15)
    #expect(try !seen(TimeOfDay(21), goodnight: night).lightIsOn)
    #expect(try seen(TimeOfDay(21), goodnight: Night(year: 2026, month: 12, day: 14)).lightIsOn)
    #expect(try seen(TimeOfDay(17, 59), goodnight: night).lightIsOn)
    #expect(try seen(TimeOfDay(22, 59), out: TimeOfDay(23)).lightIsOn)
    #expect(try !seen(TimeOfDay(23), out: TimeOfDay(23)).lightIsOn)
    #expect(try seen(TimeOfDay(12), out: TimeOfDay(9)).lightIsOn)
    #expect(try !seen(TimeOfDay(1), out: nil).lightIsOn)
  }
}
