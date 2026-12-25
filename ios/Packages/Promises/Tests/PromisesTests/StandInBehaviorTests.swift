import Foundation
import StandIns
import Testing

@testable import Promises

/// The stand-ins are what other parts are built against, so they keep the promises they stand for.
struct StandInBehaviorTests {
  let person = People.losesTrack

  func at(_ person: Person, _ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) throws
    -> Date
  {
    try #require(
      person.calendar.date(
        from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)))
  }

  @Test func anUnlockLocksAgain() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    _ = await lock.send(.unlock(.urgent), at: night)
    #expect(lock.status(at: night.addingTimeInterval(301)).isLocked)
  }

  @Test func aLockByHandEndsAtItsUnlockTime() async throws {
    let lock = StandInLock(person)
    _ = await lock.send(.lockNow(from: .app), at: try at(person, 23, 22))
    #expect(!lock.status(at: try at(person, 24, 15)).isLocked)
  }

  @Test func aSkipIsForOneNight() async throws {
    let lock = StandInLock(person)
    _ = await lock.send(.skipTonight, at: try at(person, 23, 20))
    #expect(lock.status(at: try at(person, 25, 2)).state != .skipped)
  }

  @Test func aPauseEnds() async throws {
    let lock = StandInLock(person)
    let until = try at(person, 24, 12)
    _ = await lock.send(.pause(.chosen, until: until), at: try at(person, 23, 20))
    #expect(lock.status(at: try at(person, 26, 2)).isLocked)
  }

  @Test func undoStopsAfterItsTime() async throws {
    let lock = StandInLock(person)
    let tap = try at(person, 23, 20)
    _ = await lock.send(.lockNow(from: .app), at: tap)
    let answer = await lock.send(.undo, at: tap.addingTimeInterval(3600))
    #expect(answer.status.isLocked)
  }

  @Test func lockNowInTheMorningIsRefused() async throws {
    let lock = StandInLock(person)
    let answer = await lock.send(.lockNow(from: .app), at: try at(person, 24, 8))
    #expect(!answer.status.isLocked)
    if let span = answer.status.span { #expect(span.unlock > span.lock) }
  }

  @Test func aLockThatStartedIsNotMoved() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    _ = await lock.send(.lockLater(night.addingTimeInterval(3600)), at: night)
    #expect(lock.status(at: night).isLocked)
  }

  /// Sleeps 9 am to 4 pm, so their night is still on after noon.
  @Test func aDaySleeperStaysLockedPastNoon() throws {
    let person = People.shiftWorker
    let lock = StandInLock(person)
    #expect(lock.status(at: try at(person, 24, 11)).isLocked)
    #expect(lock.status(at: try at(person, 24, 13)).isLocked)
  }

  @Test func aDaySleeperUnlocksOnTheClockWhenTheClocksChange() throws {
    let person = People.shiftWorker
    let lock = StandInLock(person)
    let span = try #require(lock.status(at: try at(person, 7, 20, month: 3)).span)
    #expect(person.calendar.component(.hour, from: span.unlock) == 16)
  }
}
