import Foundation
import Testing

@testable import Lock

/// D141: Dusk turned off from Settings. Offered only while nothing is locked, a pause included;
/// while off nothing locks, a night that starts then stays unlocked, and it comes back on by
/// itself at its end with Dusk closed. Turn on locks what's in its hours at once.
struct TurnOffTests {
  let sleep = BlockID("sleep")

  /// Set up a week before, at home, the night 10:30 pm – 7:00 am with no buffers.
  func state() -> SavedLock {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 12)
    return s
  }

  // MARK: Offered

  /// A pause is still the lock: the shield is down only for its minutes.
  @Test func notDuringAPause() {
    var s = state()
    run(&s, date(2026, 11, 17, 23))
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 23)) == nil)
    run(&s, date(2026, 11, 17, 23, 2))
    #expect(s.isPaused(sleep))
    #expect(apply(.turnOff(.week), &s, date(2026, 11, 17, 23, 2)) == .cannotTurnOff)
  }

  /// In the night's hours away from home nothing is locked, so it can be turned off; the night's
  /// hours alone, not yet reconciled, still count as locked, and so does any block the state
  /// holds on until a reconcile has let it go.
  @Test func awayInTheNightAndHoursNotYetReconciled() {
    var away = state()
    arrive(&away, homePlace, date(2026, 11, 17, 20), inside: false)
    run(&away, date(2026, 11, 17, 23))
    #expect(!away.isBlocking)
    #expect(apply(.turnOff(.tonight), &away, date(2026, 11, 17, 23)) == nil)

    var stale = state()
    run(&stale, date(2026, 11, 17, 20))
    #expect(apply(.turnOff(.tonight), &stale, date(2026, 11, 17, 23)) == .cannotTurnOff)

    // A lock whose end passed with no wake still refuses (fail closed): the end may be the
    // wall clock's, set forward. The app's reconcile on opening, by trusted time, lifts it first.
    var missed = state()
    run(&missed, date(2026, 11, 17, 23))
    #expect(apply(.turnOff(.tonight), &missed, date(2026, 11, 18, 9)) == .cannotTurnOff)
    run(&missed, date(2026, 11, 18, 9), .foreground)
    #expect(!missed.isBlocking)
    #expect(apply(.turnOff(.tonight), &missed, date(2026, 11, 18, 9)) == nil)
  }

  /// With Study on into the night, the time is when the last of them ends.
  @Test func theTimeFollowsBlocksThatOverlap() {
    var s = state()
    var late = studyBlock()
    late.id = BlockID("late")
    late.place = nil
    late.schedule = .everyDay(TimeWindow(start: time(6), end: time(9)))
    s.blocks.append(late)
    run(&s, date(2026, 11, 18, 5))
    #expect(
      TurnOffRules.lockedUntil(s, now: date(2026, 11, 18, 5), calendar: london)
        == date(2026, 11, 18, 9))
  }

  // MARK: The lengths

  @Test func eachLengthsEnd() {
    let s = state()
    let noon = date(2026, 11, 17, 12)
    #expect(
      TurnOffRules.until(.tonight, s, now: noon, calendar: london) == date(2026, 11, 18, 7))
    #expect(TurnOffRules.until(.week, s, now: noon, calendar: london) == date(2026, 11, 24, 7))
    #expect(TurnOffRules.until(.untilOn, s, now: noon, calendar: london) == nil)
    // Away inside the night's hours, tonight is this night.
    #expect(
      TurnOffRules.until(.tonight, s, now: date(2026, 11, 18, 2), calendar: london)
        == date(2026, 11, 18, 7))
  }

  // MARK: While off

  /// The monitor's wake at the night's start reads the state: nothing locks, and the schedules
  /// stay, so the night after comes back with Dusk closed.
  @Test func nothingLocksWhileOff() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    #expect(apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12)) == nil)
    let start = run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
    #expect(start.shield.isOff)
    #expect(s.runtime.scheduledWindows == [usual])
    #expect(start.turn != nil)
    run(&s, date(2026, 11, 18, 3), .sweepEnd)
    #expect(!s.isBlocking)
  }

  /// Back on by itself at tonight's end; the next night locks at its start with Dusk closed.
  @Test func backOnByItselfAndTheNextNightLocks() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12))
    run(&s, date(2026, 11, 18, 7), .windowEnd)
    #expect(s.offs.inForce == nil)
    #expect(s.offs.last?.ended == date(2026, 11, 18, 7))
    #expect(s.off(at: date(2026, 11, 18, 9)) == nil)
    let next = run(&s, date(2026, 11, 18, 22, 30), .windowStart)
    #expect(s.runtime.active[sleep] == date(2026, 11, 19, 7))
    #expect(!next.shield.isOff)
  }

  /// Hours that started while it held stay unlocked when it ends by itself, as the night that
  /// started while off does: here a Late block from 6 to 9 am, and a reconcile long after the end.
  @Test func hoursThatStartedWhileOffStayUnlocked() {
    var s = state()
    var late = studyBlock()
    late.id = BlockID("late")
    late.place = nil
    late.schedule = .everyDay(TimeWindow(start: time(6), end: time(9)))
    s.blocks.append(late)
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12))
    run(&s, date(2026, 11, 18, 6), .windowStart)
    #expect(!s.isBlocking)
    run(&s, date(2026, 11, 18, 7, 30), .weekTurn)
    #expect(!s.isBlocking)
    run(&s, date(2026, 11, 19, 6, 5), .windowStart)
    #expect(s.runtime.active[late.id] == date(2026, 11, 19, 9))
  }

  /// Turn on works at any time and locks what's in its hours at once.
  @Test func turnOnLocksAtOnce() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 12))
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
    #expect(apply(.turnOn, &s, date(2026, 11, 18, 1)) == nil)
    run(&s, date(2026, 11, 18, 1), .edit)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
    // The night counts as on from its start: its dot, its record and the free nights. Off from
    // noon to its start covered no night, so nothing is kept.
    #expect(s.offs.isEmpty)
  }

  /// Until turned on, however long: no end passes it.
  @Test func untilTurnedOnStaysOff() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 12))
    run(&s, date(2026, 12, 20, 23), .windowStart)
    #expect(!s.isBlocking)
    #expect(s.offs.inForce != nil)
  }

  /// A clock set forward past the end doesn't bring it back early; real time does (D130).
  @Test func aClockSetForwardDoesntEndIt() {
    var s = state()
    let noon = date(2026, 11, 17, 12)
    run(&s, noon, monotonic: boot(noon))
    _ = apply(.turnOff(.tonight), &s, noon)
    run(&s, noon.addingTimeInterval(60), monotonic: boot(noon))
    // Set to tomorrow night, one real minute later.
    let wall = date(2026, 11, 18, 23)
    run(&s, wall, .windowStart, monotonic: boot(wall, shift: wall.timeIntervalSince(noon) - 120))
    #expect(s.offs.inForce != nil)
    #expect(!s.isBlocking)
  }

  @Test func turnedOffAgainChangesTheEnd() {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 17, 13))
    #expect(s.offs.count == 1)
    #expect(s.offs.last?.since == date(2026, 11, 17, 12))
    #expect(s.offs.last?.until == nil)
  }
}
