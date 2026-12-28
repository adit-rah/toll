import Foundation
import Promises
import Testing

@testable import CalendarDays

private func calendar(_ zone: String) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

private let toronto = calendar("America/Toronto")

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 1) -> Date {
  var parts = DateComponents(year: 2027, month: month, day: day)
  (parts.hour, parts.minute) = (hour, minute)
  return toronto.date(from: parts) ?? .distantPast
}

private func event(_ day: Int, _ from: Int, _ hours: Double, month: Int = 1) -> EventTime {
  let start = at(day, from, month: month)
  return EventTime(start: start, end: start.addingTimeInterval(hours * 3600))
}

@Suite struct EventTimesTests {
  @Test func theEveningsLastEndAndTheMorningsFirstStart() {
    let found = EventTimes(
      of: [event(5, 9, 8), event(5, 20, 3.5), event(6, 7, 1), event(6, 10, 1)], at: at(5, 13),
      in: toronto)
    #expect(found == EventTimes(lastEnd: at(5, 23, 30), firstStart: at(6, 7)))
  }

  @Test func afterMidnightItIsStillTheSameNight() {
    let events = [event(5, 22, 3), event(6, 7, 1), event(7, 6, 1)]
    for now in [at(6, 0, 30), at(6, 2, 59), at(6, 11)] {
      #expect(EventTimes(of: events, at: now, in: toronto).lastEnd == at(6, 1))
      #expect(EventTimes(of: events, at: now, in: toronto).firstStart == at(6, 7))
    }
  }

  @Test func allDayAndDaysLongThingsSayNothing() {
    let birthday = EventTime(start: at(6, 0), end: at(7, 0), allDay: true)
    let found = EventTimes(
      of: [birthday, event(5, 18, 40), event(5, 19, 0)], at: at(5, 13), in: toronto)
    #expect(found == EventTimes(lastEnd: nil, firstStart: nil))
  }

  @Test func anEmptyCalendarGivesNoTimes() {
    #expect(
      EventTimes(of: [], at: at(5, 13), in: toronto)
        == EventTimes(lastEnd: nil, firstStart: nil))
  }

  /// The nights the clocks change: the morning is still the morning.
  @Test(arguments: [(13, 3), (6, 11)])
  func overAClockChange(day: Int, month: Int) {
    let events = [event(day, 21, 1, month: month), event(day + 1, 7, 1, month: month)]
    let found = EventTimes(of: events, at: at(day, 13, month: month), in: toronto)
    #expect(found.lastEnd == at(day, 22, month: month))
    #expect(found.firstStart == at(day + 1, 7, month: month))
  }

  @Test func whatIsAskedForCoversBothEnds() throws {
    let asked = try #require(EventTimes.asked(at: at(5, 13), in: toronto))
    #expect(asked.start == at(5, 12))
    #expect(asked.end == at(7, 3))
  }
}

@Suite struct EarlyStartsTests {
  private let usual = UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
  /// Friday 29 January.
  private let now = at(29, 18)

  private func often(_ days: [Int], at hour: Int) -> Bool {
    let events = days.map { DateInterval(start: at($0, hour), duration: 3600) }
    return EarlyStarts.often(events, usual: usual, before: now, in: toronto)
  }

  @Test func fourWorkdaysInFourWeeksIsOften() {
    #expect(often([4, 11, 18, 25], at: 7))
    #expect(!often([4, 11, 18], at: 7))
    // Saturdays aren't workdays, and a 9:00 start is no earlier than the usual unlock asks for.
    #expect(!often([2, 9, 16, 23], at: 7))
    #expect(!often([4, 11, 18, 25], at: 9))
  }
}
