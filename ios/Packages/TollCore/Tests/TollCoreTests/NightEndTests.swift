import Foundation
import Testing

@testable import TollCore

/// B-4 with Dusk closed (D130): a shield never outlives its night, though the morning's wakes come
/// before the first unlock, while the phone is off, or not at all.
struct NightEndTests {
  typealias Fakes = CoordinatorTests.Fakes
  typealias FixedClock = CoordinatorTests.FixedClock

  /// The state file before the first unlock after a restart: there, but it can't be opened.
  struct Unreadable: StatePort {
    func load() -> DuskState { DuskState() }
    func update<T>(_ body: (inout DuskState, StateAccess) -> T) -> Stored<T>? { nil }
  }

  func make(registered: [TimeWindow]) -> (Coordinator, Fakes) {
    let fakes = Fakes()
    fakes.registered = registered
    return (Coordinator(store: Unreadable(), shield: fakes, schedule: fakes, log: fakes), fakes)
  }

  @Test func aWakeAfterTheEndThatCantReadLiftsTheShield() {
    for cause in [ReconcileCause.windowEnd, .sweepStart, .sweepEnd] {
      let (coordinator, fakes) = make(registered: [usual])
      let outcome = coordinator.run(cause, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
      #expect(fakes.shields == [.off])
      #expect(outcome.access == nil)
      #expect(fakes.lines.isEmpty && fakes.windows.isEmpty)
    }
  }

  @Test func anotherWindowStillOnKeepsTheShield() {
    let study = TimeWindow(start: time(9), end: time(17))
    let (coordinator, fakes) = make(registered: [usual, study])
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 9, 30)))
    #expect(fakes.shields.isEmpty)
  }

  /// A night still on when another block's window ends in it keeps its shield.
  @Test func anEndInsideTheNightKeepsTheShield() {
    let (coordinator, fakes) = make(registered: [usual, TimeWindow(start: time(18), end: time(23))])
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 17, 23)))
    #expect(fakes.shields.isEmpty)
  }

  /// Uncertain after the end is lifted (B-4): with no names read, nothing holds now.
  @Test func withNoWindowsReadTheSweepStillLifts() {
    let (coordinator, fakes) = make(registered: [])
    coordinator.run(.sweepStart, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(fakes.shields == [.off])
  }

  /// Only wakes that come after an end: a start, a pause or the app don't lift what they can't read.
  @Test func otherWakesThatCantReadChangeNothing() {
    for cause in [ReconcileCause.windowStart, .doorStart, .doorEnd, .launch, .arrived] {
      let (coordinator, fakes) = make(registered: [])
      coordinator.run(cause, clock: FixedClock(now: date(2026, 11, 18, 10)))
      #expect(fakes.shields.isEmpty)
    }
  }

  /// The noon wake is the last chance after a morning whose wakes were all missed.
  @Test func theNoonWakeLiftsWhatTheMorningMissed() {
    let (coordinator, fakes) = make(registered: [usual])
    coordinator.run(.weekTurn, clock: FixedClock(now: date(2026, 11, 18, 12, 1)))
    #expect(fakes.shields == [.off])
    let (atWork, held) = make(registered: [usual, TimeWindow(start: time(9), end: time(17))])
    atWork.run(.weekTurn, clock: FixedClock(now: date(2026, 11, 18, 12, 1)))
    #expect(held.shields.isEmpty)
  }

  @Test func theSweepWakesThreeTimes() {
    let sweep = NightEnd.sweep(after: usual)
    #expect(sweep.start == time(7, 1))
    #expect(sweep.end == time(9, 1))
    // The warning comes where the sweep used to end; the end two hours after its start.
    #expect(sweep.end.adding(minutes: -sweep.warningMinutes) == time(7, 16))
    // DeviceActivity refuses intervals under 15 minutes.
    #expect(TimeWindow(start: sweep.start, end: sweep.end).isValid)
    #expect(sweep.warningMinutes >= TimeWindow.minimumMinutes)
    #expect(sweep.warningMinutes < TollConfig.defaults.sweep.minutes)
  }

  @Test func theSweepAfterANightCrossingMidnight() {
    let sweep = NightEnd.sweep(after: TimeWindow(start: time(9), end: time(23, 30)))
    #expect(sweep.start == time(23, 31))
    #expect(sweep.end == time(1, 31))
  }

  /// The block screen never claims a time gone by: a shield the morning's wakes missed reads
  /// "Blocked" and "This app is blocked.", with the pauses (D127, D130).
  @Test func theBlockScreenAfterTheEndIsNeutral() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    // No wake since: the state still says the night is on, but its end has passed.
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london)
    #expect(text.title == "Blocked")
    #expect(text.subtitle == "This app is blocked. 3 of 3 pauses left this week.")
    #expect(text.unlocksMax == 3)
    let site = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london, site: true)
    #expect(site.subtitle == "This site is blocked. 3 of 3 pauses left this week.")
  }

  /// A restart at 6:55 with wake at 7:00 and the first unlock at 7:30: the wakes before the unlock
  /// lift the shield, and the first that can read agrees.
  @Test func aRestartAcrossTheMorningEndsOff() {
    let (before, fakes) = make(registered: [usual])
    before.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7)))
    #expect(fakes.shields == [.off])
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    run(
      &s, date(2026, 11, 18, 7, 30), .sweepEnd,
      monotonic: boot(date(2026, 11, 18, 7, 30), id: "next"))
    #expect(!s.isBlocking)
  }
}
