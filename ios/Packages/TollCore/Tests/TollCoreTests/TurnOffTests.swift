import Foundation
import Testing

@testable import TollCore

/// D141: Dusk turned off from Settings. Offered only while nothing is locked, a pause included;
/// while off nothing locks, a night that starts then stays unlocked, and it comes back on by
/// itself at its end with Dusk closed. Turn on locks what's in its hours at once.
struct TurnOffTests {
  let sleep = BlockID("sleep")

  /// Set up a week before, at home, the night 10:30 pm – 7:00 am with no buffers.
  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.trial.start = date(2026, 11, 10, 12)
    s.trial.purchased = true
    return s
  }

  // MARK: Offered

  @Test func offeredOnlyWhileNothingIsLocked() {
    var s = state()
    run(&s, date(2026, 11, 17, 23))
    #expect(s.isBlocking)
    #expect(
      TurnOffRules.row(s, now: date(2026, 11, 17, 23), calendar: london)
        == .lockedUntil(date(2026, 11, 18, 7)))
    #expect(apply(.turnOff(.tonight), &s, date(2026, 11, 17, 23)) == .cannotTurnOff)
    #expect(s.offs.isEmpty)
    #expect(Copy.TurnOff.after("7:00 am") == "You can turn Dusk off after 7:00 am")

    run(&s, date(2026, 11, 18, 9))
    #expect(TurnOffRules.row(s, now: date(2026, 11, 18, 9), calendar: london) == .offer)
    #expect(apply(.turnOff(.tonight), &s, date(2026, 11, 18, 9)) == nil)
    #expect(s.off(at: date(2026, 11, 18, 9)) != nil)
  }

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

  @Test func notBeforeSetupNorAfterTheFreeNights() {
    var fresh = setUp()
    #expect(TurnOffRules.row(fresh, now: date(2026, 11, 17, 12), calendar: london) == .hidden)
    #expect(apply(.turnOff(.tonight), &fresh, date(2026, 11, 17, 12)) == .cannotTurnOff)

    var ended = state()
    ended.trial.purchased = false
    run(&ended, date(2026, 11, 30, 12))
    #expect(!ended.trial.entitled)
    #expect(TurnOffRules.row(ended, now: date(2026, 11, 30, 12), calendar: london) == .hidden)
    #expect(apply(.turnOff(.tonight), &ended, date(2026, 11, 30, 12)) == .cannotTurnOff)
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

  /// The buffer after waking is the lock's end; a night only on weekdays comes back on the first
  /// one after the week.
  @Test func lengthsFollowTheLock() {
    var s = state()
    s.after = .growing(from: 15, to: 30)
    #expect(
      TurnOffRules.until(.tonight, s, now: date(2026, 11, 17, 12), calendar: london)
        == date(2026, 11, 18, 7, 15))
    var weekdays = state()
    weekdays.blocks[0].schedule = WeeklySchedule(rules: [
      .init(days: Weekday.weekdays, window: usual)
    ])
    // Friday noon: tonight is Friday's, ending Saturday; a week on, Thursday's ends Friday, so
    // Friday's night locks again.
    #expect(
      TurnOffRules.until(.tonight, weekdays, now: date(2026, 11, 20, 12), calendar: london)
        == date(2026, 11, 21, 7))
    #expect(
      TurnOffRules.until(.week, weekdays, now: date(2026, 11, 20, 12), calendar: london)
        == date(2026, 11, 27, 7))
  }

  /// Today, tomorrow, a weekday within the week, and further on with its date, so a week from
  /// today's weekday doesn't read as today.
  @Test func backOnReadsPlainly() {
    var us = london
    us.locale = Locale(identifier: "en_US")
    let now = date(2026, 11, 17, 12)
    func back(_ at: Date) -> String {
      Copy.TurnOff.backOn(at, now: now, calendar: us).replacingOccurrences(
        of: "\u{202F}", with: " ")
    }
    #expect(back(date(2026, 11, 17, 19)) == "Back on at 7:00 pm")
    #expect(back(date(2026, 11, 18, 7, 15)) == "Back on tomorrow at 7:15 am")
    #expect(back(date(2026, 11, 20, 7)) == "Back on Friday at 7:00 am")
    #expect(back(date(2026, 11, 24, 7)) == "Back on Tuesday, Nov 24 at 7:00 am")
    #expect(Copy.TurnOff.until(nil, now: now, calendar: us) == "Until you turn it on")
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

  /// Off stays off through a restart and a save: the file holds it, and a later build's reader.
  @Test func staysOffThroughTheFile() throws {
    var s = state()
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.week), &s, date(2026, 11, 17, 12))
    #expect(s.reader == 11)
    let data = try DuskStore.encoder.encode(s)
    var after = DuskStore.decode(data)
    #expect(after.offs == s.offs)
    // After a restart there is no anchor: the wall clock decides, and it's still off.
    run(&after, date(2026, 11, 18, 22, 30), .windowStart, monotonic: boot(.now, id: "other"))
    #expect(!after.isBlocking)
  }

  /// An entry whose times can't be read is dropped: an unreadable file never means off.
  @Test func unreadableMeansOn() throws {
    let json = """
      {"schema":11,"minReader":11,"offs":[{"since":"2026-11-17T12:00:00Z","until":"soon"},
      {"until":"2026-11-24T07:00:00Z"},{"since":"2026-11-17T12:00:00Z","ended":7}]}
      """
    let reading = DuskStore.reading(Data(json.utf8))
    #expect(reading.state.offs.isEmpty)
    #expect(reading.lost == 3)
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

  /// Ended ones go after `off.keepDays`; the free nights keep the nights they skipped.
  @Test func oldOnesGo() {
    var s = state()
    s.offs = [DuskOff(since: date(2026, 10, 1, 12), until: nil, ended: date(2026, 10, 3, 12))]
    run(&s, date(2026, 11, 17, 12))
    #expect(s.offs.isEmpty)
    var trial = state()
    trial.trial.purchased = false
    trial.trial.start = date(2026, 11, 1, 12)
    // Off through the 2nd's night: the free nights keep that night as skipped, and the turn off
    // goes like any other.
    trial.offs = [DuskOff(since: date(2026, 11, 2, 20), until: nil, ended: date(2026, 11, 3, 8))]
    run(&trial, date(2026, 11, 17, 12))
    #expect(trial.offs.isEmpty)
    #expect(trial.trial.skipped == ["2026-11-02"])
  }

  @Test func migratesFromTen() throws {
    let json = #"{"schema":10,"minReader":10,"blocks":[]}"#
    let reading = DuskStore.reading(Data(json.utf8))
    #expect(reading.state.schema == DuskState.schema)
    #expect(reading.state.offs.isEmpty)
    #expect(reading.state.reader == DuskState.minReader)
  }
}
