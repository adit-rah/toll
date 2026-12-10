import Foundation
import Testing

@testable import TollCore

/// D148 (#256): a block that's on ends at the instant it was given, whatever time zone the phone
/// shows afterwards. The next nights follow the new zone, and Turn Dusk off stays refused until
/// that instant.
struct TimeZoneLockTests {
  let sleep = BlockID("sleep")
  let tokyo = calendar("Asia/Tokyo")
  let newYork = calendar("America/New_York")

  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    return s
  }

  /// Locked at 11 pm in London: the night ends at 7 am London.
  func lockedInLondon(_ night: Date = date(2026, 11, 17, 23)) -> DuskState {
    var s = state()
    run(&s, night, .windowStart)
    return s
  }

  // MARK: London to Tokyo and back

  /// The ticket's case: 11 pm in London is 8 am in Tokyo, outside 10:30 pm to 7 am there. The
  /// lock holds at once and an hour later, and comes back to London unchanged.
  @Test func londonToTokyoAndBackKeepsTheLock() {
    var s = lockedInLondon()
    let end = date(2026, 11, 18, 7)
    #expect(s.runtime.active[sleep] == end)
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    #expect(s.runtime.active[sleep] == end)
    run(&s, date(2026, 11, 18, 0, 1), .sweepStart, calendar: tokyo)
    #expect(s.runtime.active[sleep] == end)
    run(&s, date(2026, 11, 18, 1), .foreground)
    #expect(s.runtime.active[sleep] == end)
    run(&s, date(2026, 11, 18, 7, 1), .windowEnd)
    #expect(!s.isBlocking)
  }

  /// Staying in Tokyo: the London night ends at 7 am London (4 pm Tokyo), then Tokyo's own night
  /// locks at 10:30 pm Tokyo.
  @Test func inTokyoTheNextNightIsTokyos() {
    var s = lockedInLondon()
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    run(&s, date(2026, 11, 18, 6, 59), .weekTurn, calendar: tokyo)
    #expect(s.isBlocking)
    run(&s, date(2026, 11, 18, 7), .windowEnd, calendar: tokyo)
    #expect(!s.isBlocking)
    #expect(s.runtime.lastEnd[sleep] == date(2026, 11, 18, 7))
    run(&s, date(2026, 11, 18, 22, 30, in: "Asia/Tokyo"), .windowStart, calendar: tokyo)
    #expect(s.runtime.active[sleep] == date(2026, 11, 19, 7, in: "Asia/Tokyo"))
  }

  // MARK: Forward and back

  /// West, to New York: 11 pm London is 6 pm there. The London night holds, and New York's night
  /// at 10:30 pm there, which starts inside it, carries it on to 7 am New York. Never shorter.
  @Test func westTheLockHoldsAndTheNewNightCarriesOn() {
    var s = lockedInLondon()
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: newYork)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
    run(&s, date(2026, 11, 17, 22, 30, in: "America/New_York"), .windowStart, calendar: newYork)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7, in: "America/New_York"))
  }

  /// East by an hour, to Paris: Paris's night contains now but ends at 6 am London. The lock keeps
  /// the later end it was given.
  @Test func eastByAnHourKeepsTheLaterEnd() {
    var s = lockedInLondon()
    let paris = calendar("Europe/Paris")
    run(&s, date(2026, 11, 17, 23, 30), .foreground, calendar: paris)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
    run(&s, date(2026, 11, 18, 6, 30), .windowEnd, calendar: paris)
    #expect(s.isBlocking)
    run(&s, date(2026, 11, 18, 7), .windowEnd, calendar: paris)
    #expect(!s.isBlocking)
  }

  /// A night that ended isn't locked again by a zone whose night is still under way (B-4): in New
  /// York at 3 am, that night began before the London night's end.
  @Test func anEndedNightIsntLockedAgainFurtherWest() {
    var s = lockedInLondon()
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    run(&s, date(2026, 11, 18, 7, 1), .weekTurn, calendar: tokyo)
    #expect(!s.isBlocking)
    run(&s, date(2026, 11, 18, 8), .foreground, calendar: newYork)
    #expect(!s.isBlocking)
  }

  // MARK: Daylight saving

  /// London's clocks go back in the night of 24 to 25 October: the night is nine and a half hours.
  /// Moved to Tokyo mid-night, it ends at 7 am London's winter time, not summer time's.
  @Test func aNightAcrossLondonsClockChangeEndsAtItsOwnSevenAm() {
    var s = lockedInLondon(date(2026, 10, 24, 23))
    #expect(s.runtime.active[sleep] == date(2026, 10, 25, 7))
    run(&s, date(2026, 10, 24, 23, 30), .foreground, calendar: tokyo)
    #expect(s.runtime.active[sleep] == date(2026, 10, 25, 7))
    run(&s, date(2026, 10, 25, 6, 59), .sweepEnd, calendar: tokyo)
    #expect(s.isBlocking)
    run(&s, date(2026, 10, 25, 7), .windowEnd, calendar: tokyo)
    #expect(!s.isBlocking)
  }

  /// New York's clocks go back in the night of 31 October to 1 November. Locked there, moved to
  /// London: the night ends at 7 am New York's winter time, an hour after summer time's would.
  @Test func aNightAcrossNewYorksClockChangeKeepsItsLongerEnd() {
    var s = state()
    run(&s, date(2026, 10, 31, 23, in: "America/New_York"), .windowStart, calendar: newYork)
    let end = date(2026, 11, 1, 7, in: "America/New_York")
    #expect(s.runtime.active[sleep] == end)
    run(&s, date(2026, 11, 1, 4), .foreground)
    #expect(s.runtime.active[sleep] == end)
    run(&s, end.addingTimeInterval(-60), .weekTurn)
    #expect(s.isBlocking)
    run(&s, end, .weekTurn)
    #expect(!s.isBlocking)
  }

  // MARK: Day sleep (D140)

  /// Asleep 8 am to 4 pm in London, moved to Tokyo at 9 am London (6 pm Tokyo): locked to 4 pm
  /// London (1 am Tokyo), then Tokyo's day at 8 am there.
  @Test func aDaySleepHoldsToItsEndThenFollowsTokyo() {
    var s = state()
    s.blocks = [sleepBlock(TimeWindow(start: time(8), end: time(16)))]
    run(&s, date(2026, 11, 17, 9), .windowStart)
    let end = date(2026, 11, 17, 16)
    run(&s, date(2026, 11, 17, 9, 5), .foreground, calendar: tokyo)
    #expect(s.runtime.active[sleep] == end)
    run(&s, end.addingTimeInterval(-60), .weekTurn, calendar: tokyo)
    #expect(s.isBlocking)
    run(&s, end, .windowEnd, calendar: tokyo)
    #expect(!s.isBlocking)
    run(&s, date(2026, 11, 18, 8, in: "Asia/Tokyo"), .windowStart, calendar: tokyo)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 16, in: "Asia/Tokyo"))
  }

  // MARK: Turn Dusk off

  /// The ticket's second half: in Tokyo, Turn off is refused at once and an hour later, and after
  /// going back to London too, until the London night's end.
  @Test func turnOffStaysRefusedAfterAZoneChange() {
    var s = lockedInLondon()
    let end = date(2026, 11, 18, 7)
    for at in [date(2026, 11, 17, 23, 1), date(2026, 11, 18, 0, 1)] {
      run(&s, at, .foreground, calendar: tokyo)
      #expect(
        Engine.apply(.turnOff(.untilOn), to: &s, now: at, calendar: tokyo) == .cannotTurnOff)
      #expect(TurnOffRules.row(s, now: at, calendar: tokyo) == .lockedUntil(end))
    }
    run(&s, date(2026, 11, 18, 1), .foreground)
    #expect(apply(.turnOff(.untilOn), &s, date(2026, 11, 18, 1)) == .cannotTurnOff)
    #expect(s.offs.isEmpty)
    run(&s, date(2026, 11, 18, 7, 1), .foreground, calendar: tokyo)
    #expect(
      Engine.apply(.turnOff(.tonight), to: &s, now: date(2026, 11, 18, 7, 1), calendar: tokyo)
        == nil)
  }

  // MARK: What can't hold it

  /// Leaving home still lifts the night (B-1): a zone change holds a lock, not a place.
  @Test func leavingHomeStillLifts() {
    var s = lockedInLondon()
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    arrive(&s, homePlace, date(2026, 11, 17, 23, 30), inside: false)
    run(&s, date(2026, 11, 17, 23, 30), .left, calendar: tokyo)
    #expect(!s.isBlocking)
  }

  /// After a restart there's no anchor and the wall clock decides (D12). Set back to the afternoon
  /// before, it is further from the end than the night is long, so it doesn't hold the lock.
  @Test func aClockSetBackAfterARestartDoesntHoldIt() {
    var s = lockedInLondon()
    let wall = date(2026, 11, 17, 18)
    run(&s, wall, .foreground, monotonic: boot(wall, id: "after"))
    #expect(!s.isBlocking)
  }
}
