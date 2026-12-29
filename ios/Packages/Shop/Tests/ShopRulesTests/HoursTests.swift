import Foundation
import Promises
import Testing

@testable import ShopRules

struct HoursTests {
  private func hours(_ now: Date, _ lock: LockStatus = open(), _ hours: UsualHours? = usual)
    -> ShopHours
  {
    Opening.hours(at: now, lock: lock, usual: hours, calendar: calendar)
  }

  @Test func closesAnHourBeforeTheLockAndOpensWhenAppsUnlock() {
    #expect(hours(date(1, 4, 22, 9)) == .open(until: date(1, 4, 22, 10)))
    #expect(hours(date(1, 4, 22, 10)) == .closed(until: date(1, 5, 7)))
    #expect(hours(date(1, 5, 1)) == .closed(until: date(1, 5, 7)))
    #expect(hours(date(1, 5, 7)) == .open(until: date(1, 5, 22, 10)))
  }

  @Test func someoneWhoLocksAtHalfPastTwo() {
    let late = UsualHours(every: .init(lock: TimeOfDay(2, 30), unlock: TimeOfDay(10)))
    // Shut anyway from midnight until 5.
    #expect(hours(date(1, 5, 1, 29), open(), late) == .closed(until: date(1, 5, 10)))
    #expect(hours(date(1, 5, 1, 30), open(), late) == .closed(until: date(1, 5, 10)))
  }

  @Test func someoneWhoSleepsByDay() {
    let day = UsualHours(every: .init(lock: TimeOfDay(9), unlock: TimeOfDay(16)))
    #expect(hours(date(1, 5, 8), open(), day) == .closed(until: date(1, 5, 16)))
    #expect(hours(date(1, 5, 15, 59), open(), day) == .closed(until: date(1, 5, 16)))
    #expect(hours(date(1, 5, 16), open(), day) == .open(until: date(1, 6, 0)))
  }

  @Test func theNightsOwnTimesCountOnAChangedNight() {
    let early = Span(lock: date(1, 4, 21), unlock: date(1, 5, 7))
    #expect(hours(date(1, 4, 20), open(early)) == .closed(until: date(1, 5, 7)))
  }

  @Test func onASkippedNightTheUsualTimesStand() {
    #expect(hours(date(1, 4, 22, 30), open(nil, .skipped)) == .closed(until: date(1, 5, 7)))
  }

  @Test func closedForAsLongAsAppsAreLocked() {
    let span = Span(lock: date(1, 4, 20), unlock: date(1, 5, 9))
    let locked = open(span, .locked(.init(since: date(1, 4, 20))))
    #expect(hours(date(1, 5, 8), locked) == .closed(until: date(1, 5, 9)))
  }

  @Test func withNoTimesItStillCloses() {
    #expect(hours(date(1, 4, 21, 30), open(), nil) == .closed(until: date(1, 5, 7)))
    #expect(hours(date(1, 4, 12), open(), nil) == .open(until: date(1, 4, 21)))
  }

  @Test func bothClockChanges() {
    // Toronto: March 14 2027 and November 7 2027.
    for (month, day) in [(3, 13), (11, 6)] {
      #expect(hours(date(month, day, 22, 10)) == .closed(until: date(month, day + 1, 7)))
      #expect(hours(date(month, day, 22, 9)) == .open(until: date(month, day, 22, 10)))
      #expect(hours(date(month, day + 1, 6, 59)) == .closed(until: date(month, day + 1, 7)))
    }
  }
}
