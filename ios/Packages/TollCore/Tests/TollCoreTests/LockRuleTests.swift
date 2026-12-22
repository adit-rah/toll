import Foundation
import Testing

@testable import TollCore

/// #313: each ended night is on time, late, missed, not due, or one the log can't explain. The
/// night is the 16th: lock at 10:30 pm, to 7 am.
struct LockRuleTests {
  let sleep = BlockID("sleep")
  let start = date(2026, 11, 16, 22, 30)

  func line(
    _ at: Date, _ cause: ReconcileCause, on: Bool = false, home: Bool? = true,
    screenTime: Bool? = true, entitled: Bool = true, elsewhere: Bool = false
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: on, changed: false, home: home,
      inWindow: at >= start && at < date(2026, 11, 17, 7), entitled: entitled,
      active: on ? [sleep] : [], screenTime: screenTime,
      heldElsewhere: elsewhere ? [sleep] : nil)
  }

  func night(
    _ lines: [Transition], state changed: DuskState? = nil, now: Date = date(2026, 11, 17, 9),
    calendar: Calendar = london
  ) throws -> LockOutcome {
    let state = changed ?? self.state()
    let block = try #require(state.sleepBlock)
    let nights = NightFacts.ended(
      log: lines, sleep: block, gap: state.gap, after: state.after,
      since: state.setupFinishedAt, now: now, calendar: calendar, off: state.offs,
      location: state.location
    )
    let night = nights.last { $0.night == calendar.startOfDay(for: start) }
    return try #require(night).outcome
  }

  func state(setup: Date = date(2026, 11, 10, 12)) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = setup
    return s
  }

  var homeAt6: Transition { line(date(2026, 11, 16, 18), .arrived) }
  var awayAt6: Transition { line(date(2026, 11, 16, 18), .left, home: false) }
  func at(_ hour: Int, _ minute: Int = 0) -> Date {
    date(2026, 11, hour < 12 ? 17 : 16, hour, minute)
  }

  @Test func withinFiveMinutesIsOnTime() throws {
    #expect(try night([homeAt6, line(at(22, 30), .windowStart, on: true)]) == .onTime)
    #expect(try night([homeAt6, line(at(22, 35), .windowStart, on: true)]) == .onTime)
    #expect(try night([homeAt6, line(at(22, 36), .windowStart, on: true)]) == .late)
  }

  /// Opening Dusk locked it: the start's wake never came.
  @Test func lockedByOpeningDuskIsLate() throws {
    #expect(try night([homeAt6, line(at(23, 40), .foreground, on: true)]) == .late)
  }

  @Test func afterAnArrivalItIsMeasuredFromThere() throws {
    #expect(try night([awayAt6, line(at(23, 40), .arrived, on: true)]) == .onTime)
    let arrived = line(at(23, 40), .arrived)
    #expect(try night([awayAt6, arrived, line(at(23, 50), .foreground, on: true)]) == .onTime)
    #expect(try night([awayAt6, arrived, line(at(23, 51), .foreground, on: true)]) == .late)
    #expect(try night([awayAt6, arrived, line(at(7), .windowEnd)]) == .missed)
  }

  /// Found home with no arrival: iOS never said when, so it isn't called late or on time.
  @Test func homeWithNoArrivalCantBeTold() throws {
    #expect(try night([awayAt6, line(at(23, 40), .foreground, on: true)]) == .unknown)
  }

  @Test func dueAndNeverLockedIsMissed() throws {
    #expect(try night([homeAt6]) == .missed)
    #expect(
      try night([homeAt6, line(at(22, 30), .windowStart), line(at(7), .windowEnd)]) == .missed)
    // Two hours at home unlocked, then out.
    #expect(try night([homeAt6, line(at(0, 30), .left, home: false)]) == .missed)
    // Dusk heard only later that the phone was out; since when isn't known.
    #expect(try night([homeAt6, line(at(0, 30), .foreground, home: false)]) == .unknown)
  }

  @Test func aNightTheyChoseIsNotDue() throws {
    #expect(try night([awayAt6]) == .notDue)
    #expect(try night([homeAt6, line(at(22, 31), .left, home: false)]) == .notDue)
    #expect(try night([line(at(20), .permission, screenTime: false)]) == .notDue)
    #expect(try night([line(at(20), .entitlement, entitled: false)]) == .notDue)
    var off = state()
    off.offs = [DuskOff(since: at(20), until: at(7))]
    #expect(try night([homeAt6], state: off) == .notDue)
    var switched = state()
    switched.blocks[0].isOn = false
    #expect(try night([homeAt6], state: switched) == .notDue)
  }

  /// Screen Time back at 11 pm: the lock is due from then.
  @Test func screenTimeGivenBack() throws {
    let gone = line(at(20), .permission, screenTime: false)
    #expect(try night([gone, line(at(23), .permission, on: true)]) == .onTime)
    #expect(
      try night([gone, line(at(23), .permission), line(at(23, 20), .foreground, on: true)])
        == .late)
  }

  @Test func withNoWordOfTheNightItCantBeTold() throws {
    #expect(try night([]) == .unknown)
    #expect(try night([line(at(18), .foreground, home: nil)]) == .unknown)
  }

  /// Without location the night locks anywhere, so no word of home is needed.
  @Test func withoutLocationHomeDoesntMatter() throws {
    var s = state()
    s.location = .scheduleOnly
    #expect(try night([line(at(18), .foreground, home: nil)], state: s) == .missed)
  }

  /// Setup finished during the night: due from then. New hours can start a lock by themselves.
  @Test func setupAndEdits() throws {
    let s = state(setup: at(23))
    #expect(try night([line(at(23), .edit, on: true)], state: s) == .onTime)
    #expect(try night([line(at(23), .edit, home: false)], state: s) == .notDue)
    #expect(try night([homeAt6, line(at(23), .edit, on: true)]) == .unknown)
  }

  @Test func aPauseDoesntChangeIt() throws {
    var paused = line(at(23), .doorStart, on: true)
    paused.door = .open
    #expect(try night([homeAt6, line(at(22, 30), .windowStart, on: true), paused]) == .onTime)
  }

  /// Held by another time zone's hours (D148), so this zone's plan can't call it late or missed.
  @Test func aChangeOfTimeZoneCantBeTold() throws {
    let held = line(at(23, 30), .foreground, on: true, elsewhere: true)
    #expect(try night([homeAt6, held, line(at(7), .windowEnd)]) == .unknown)
  }

  /// The clocks go back at 2 am on 25 October 2026 and forward on 28 March 2027.
  @Test func clockChanges() throws {
    for (day, month, year) in [(24, 10, 2026), (27, 3, 2027)] {
      let start = date(year, month, day, 22, 30)
      var s = state(setup: date(2026, 10, 1, 12))
      s.location = .scheduleOnly
      func outcome(_ lock: Date?) -> LockOutcome? {
        let before = line(start.addingTimeInterval(-3600), .foreground)
        return NightFacts.ended(
          log: [before] + (lock.map { [line($0, .windowStart, on: true)] } ?? []),
          sleep: s.blocks[0], since: date(year, month, day, 13),
          now: start.addingTimeInterval(11 * 3600), calendar: london, location: s.location
        ).last?.outcome
      }
      #expect(outcome(start) == .onTime)
      #expect(outcome(start.addingTimeInterval(1200)) == .late)
      #expect(outcome(nil) == .missed)
    }
  }

  /// Sleep in the day, 8 am to 4 pm, is one night across noon (D140).
  @Test func sleepInTheDay() throws {
    let block = sleepBlock(TimeWindow(start: time(8), end: time(16)))
    func outcomes(_ lines: [Transition]) -> [LockOutcome] {
      NightFacts.ended(
        log: lines, sleep: block, since: date(2026, 11, 17, 7), now: date(2026, 11, 17, 20),
        calendar: london
      ).filter { $0.plannedStart == date(2026, 11, 17, 8) }.map(\.outcome)
    }
    let home = line(date(2026, 11, 17, 7, 30), .arrived)
    #expect(outcomes([home, line(date(2026, 11, 17, 8), .windowStart, on: true)]) == [.onTime])
    #expect(outcomes([home, line(date(2026, 11, 17, 13), .foreground, on: true)]) == [.late])
    #expect(outcomes([home]) == [.missed])
  }

  /// Tonight's card and the record can't disagree: both read this.
  @Test func tonightAndYourSleepAgree() {
    let logs = [
      [homeAt6], [awayAt6], [], [homeAt6, line(at(23, 40), .foreground, on: true)],
      [awayAt6, line(at(23, 40), .arrived)],
    ]
    for log in logs {
      let s = state(setup: date(2026, 11, 16, 12))
      let now = date(2026, 11, 17, 9)
      let sleep = YourSleep(state: s, log: log, history: [], now: now, calendar: london)
      #expect(
        MissedNight.check(s, log: log, now: now, calendar: london)
          == ((sleep.record?.missed ?? 0) == 1))
    }
  }
}
