import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D141: Dusk turned off from Settings. Offered only while nothing is locked, a pause included;
/// while off nothing locks, a night that starts then stays unlocked, and it comes back on by
/// itself at its end with Dusk closed. Turn on locks what's in its hours at once.
struct TurnOffTests {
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
