import Foundation
import Promises
import Testing
import Words

private let toronto: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

private func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, year: Int = 2026) -> Date
{
  toronto.date(
    from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

private func plain(_ text: String) -> String {
  text.replacingOccurrences(of: "\u{a0}", with: " ")
}

@Test(arguments: [
  (23, 10, "11:10 pm"), (7, 0, "7:00 am"), (0, 0, "midnight"), (12, 0, "noon"),
  (0, 10, "12:10 am"), (12, 5, "12:05 pm"), (14, 0, "2:00 pm"),
])
func times(hour: Int, minute: Int, written: String) {
  #expect(plain(Format.time(TimeOfDay(hour, minute))) == written)
}

@Test func theShortFormDropsMinutesOnlyOnTheHour() {
  #expect(plain(Format.time(TimeOfDay(14), .short)) == "2 pm")
  #expect(plain(Format.time(TimeOfDay(14, 30), .short)) == "2:30 pm")
  #expect(Format.time(TimeOfDay(23, 10)) == "11:10\u{a0}pm")
}

@Test func rangesUseTo() {
  #expect(plain(Format.range(TimeOfDay(21, 30), TimeOfDay(22, 30))) == "9:30 pm to 10:30 pm")
}

@Test(arguments: [
  (1, "1 minute"), (5, "5 minutes"), (60, "1 hour"), (120, "2 hours"), (433, "7 h 13 min"),
  (425, "7 h 05 min"), (0, "0 minutes"),
])
func lengths(minutes: Int, written: String) {
  #expect(plain(Format.length(minutes: minutes).text) == written)
}

@Test func voiceOverHearsALengthInWords() {
  #expect(plain(Format.length(minutes: 433).voice) == "7 hours 13 minutes")
}

@Test func counts() {
  #expect(plain(Format.apps(1)) == "1 app")
  #expect(plain(Format.apps(6)) == "6 apps")
  #expect(plain(Format.count(9, of: 28, "nights")) == "9 of 28 nights")
}

@Test(arguments: [
  (at(12, 25, 23), "today"), (at(12, 26, 0, 30), "tomorrow"), (at(12, 24, 9), "yesterday"),
  (at(12, 31, 9), "Thursday"), (at(1, 9, 9, year: 2027), "Saturday, January 9"),
  (at(12, 20, 9), "Sunday, December 20"),
])
func days(date: Date, written: String) {
  #expect(plain(Format.day(date, now: at(12, 25, 8), in: toronto)) == written)
}

@Test func aMomentSaysItsDayOnlyWhenItNeedsTo() {
  func say(_ date: Date, at now: Date) -> String {
    plain(Format.moment(date, now: now, in: toronto))
  }
  #expect(say(at(12, 26, 7), at: at(12, 25, 23)) == "7:00 am")
  #expect(say(at(12, 25, 7), at: at(12, 25, 2, 30)) == "7:00 am")
  #expect(say(at(12, 26, 23, 10), at: at(12, 25, 23, 30)) == "tomorrow at 11:10 pm")
  // Someone who sleeps by day, told the evening before noon.
  #expect(say(at(12, 26, 9), at: at(12, 25, 8)) == "tomorrow at 9:00 am")
  #expect(say(at(12, 28, 9), at: at(12, 25, 8)) == "Monday at 9:00 am")
}

/// The night the clocks go forward has 23 hours and the night they go back has 25.
@Test(arguments: [(3, 7, 8), (10, 31, 1)])
func theClocksChangingDoesNotMoveADay(month: Int, evening: Int, next: Int) {
  let nextMonth = month == 10 ? 11 : month
  let morning = at(nextMonth, next, 7)
  #expect(plain(Format.moment(morning, now: at(month, evening, 23), in: toronto)) == "7:00 am")
  #expect(Format.day(morning, now: at(month, evening, 23), in: toronto) == "tomorrow")
}

@Test func aPhoneOnAnotherCalendarStillGetsTheseMonths() {
  var buddhist = Calendar(identifier: .buddhist)
  buddhist.timeZone = toronto.timeZone
  #expect(plain(Format.monthDay(at(1, 9, 9), in: buddhist)) == "January 9")
}

@Test func midnightEndsTheDayItClosed() {
  func say(_ day: Int, at now: Date) -> String {
    plain(Format.moment(at(12, day, 0), now: now, in: toronto))
  }
  #expect(say(26, at: at(12, 25, 10)) == "midnight")
  #expect(say(27, at: at(12, 25, 10)) == "tomorrow at midnight")
  #expect(say(28, at: at(12, 25, 10)) == "Sunday at midnight")
  #expect(say(27, at: at(12, 26, 0, 30)) == "midnight")
}
