import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D138: from bed until wake, someone lying awake can open Before bed's helpers. Only while the
/// night is locked and not paused, with the helpers on; opening one never lifts the lock, and the
/// night record's `helper` still means one opened before bed.
struct HelpersInBedTests {
  let gap = BeforeBedTests()

  /// Tuesday's night, locked from 10:15 pm; bed at 10:30, wake at 7:00.
  func locked() -> DuskState {
    var state = gap.installed()
    run(&state, date(2026, 11, 17, 22, 15), .windowStart)
    return state
  }

  func home(_ state: DuskState, _ now: Date) -> HomeSnapshot {
    HomeSnapshot(state: state, log: [], now: now, calendar: london)
  }

  @Test func fromBedUntilWake() {
    let state = locked()
    // In the gap it's Before sleep's, with its minutes.
    let before = home(state, date(2026, 11, 17, 22, 20))
    #expect(!before.helpersInBed && before.untilBed == 10)
    for now in [date(2026, 11, 17, 22, 30), date(2026, 11, 18, 2, 40), date(2026, 11, 18, 6, 59)] {
      let night = home(state, now)
      #expect(night.helpersInBed, "\(now)")
      #expect(night.untilBed == nil)
    }
    // Before the lock, and from wake on.
    #expect(!home(gap.installed(), date(2026, 11, 17, 21)).helpersInBed)
    #expect(!home(state, date(2026, 11, 18, 7, 0)).helpersInBed)
  }

  @Test func notDuringAPauseNorWithTheHelpersOff() {
    var paused = locked()
    #expect(apply(.startDoor(), &paused, date(2026, 11, 18, 1)) == nil)
    run(&paused, date(2026, 11, 18, 1, 2), .doorStart)
    #expect(!home(paused, date(2026, 11, 18, 1, 2)).helpersInBed)

    var off = locked()
    #expect(apply(.helpers(Helpers(on: false)), &off, date(2026, 11, 18, 1)) == nil)
    #expect(!home(off, date(2026, 11, 18, 1)).helpersInBed)
  }

  /// A helper is a log line and nothing else: the shield stays whole and the pauses untouched.
  @Test func openingOneNeverOpensAnApp() {
    var state = locked()
    let before = run(&state, date(2026, 11, 18, 2, 39))
    let pauses = state.supplies
    for helper in Helper.allCases {
      let effects = run(&state, date(2026, 11, 18, 2, 40), helper.cause)
      #expect(effects.shield == before.shield && !effects.shield.isOff)
      #expect(state.door == nil && state.supplies == pauses)
    }
    #expect(home(state, date(2026, 11, 18, 2, 41)).helpersInBed)
  }

  /// The record's private field keeps its meaning: the last helper opened before bed.
  @Test func theRecordKeepsBeforeBedsHelper() {
    func night(_ extra: [Transition]) -> NightFacts? {
      let log =
        [
          gap.line(date(2026, 11, 17, 22, 15), .windowStart),
          gap.line(date(2026, 11, 18, 7), .windowEnd, on: false),
        ] + extra
      let state = gap.installed()
      return NightFacts.ended(
        log: log.sorted { $0.at < $1.at }, sleep: sleepBlock(), gap: state.gap,
        after: state.after, since: date(2026, 11, 17, 12), now: date(2026, 11, 18, 9),
        calendar: london
      ).first
    }
    #expect(night([gap.line(date(2026, 11, 18, 2, 40), .helperWords)])?.helper == nil)
    #expect(
      night([
        gap.line(date(2026, 11, 17, 22, 20), .helperList),
        gap.line(date(2026, 11, 18, 2, 40), .helperWords),
      ])?.helper == .list)
  }

  @Test func theWords() {
    #expect(Copy.Helpers.inBedCapsule == "Lying awake?")
    #expect(Copy.Helpers.inBedAdvice.hasPrefix("If it's been a while, get up"))
  }
}
