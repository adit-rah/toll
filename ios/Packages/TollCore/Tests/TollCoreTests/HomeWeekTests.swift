import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Home's This week counts Sleep nights and "Never mind" taps only (#44, D24).
struct HomeWeekTests {
  let sleep = BlockID("sleep")
  let study = BlockID("study")

  func state(setup: Date = date(2026, 11, 1, 12)) -> DuskState {
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    s.setupFinishedAt = setup
    return s
  }

  func line(
    _ at: Date, _ cause: ReconcileCause, active: [BlockID], home: Bool? = true,
    inWindow: Bool = true, entitled: Bool = true
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: home,
      inWindow: inWindow, entitled: entitled, active: active)
  }

  /// Sleep on from 10:30 pm on each of these November days.
  func nights(_ days: [Int]) -> [Transition] {
    days.map { line(date(2026, 11, $0, 22, 30), .windowStart, active: [sleep]) }
  }

  func week(_ s: DuskState, _ now: Date, _ log: [Transition]) -> HomeSnapshot {
    HomeSnapshot(state: s, log: log.sorted { $0.at < $1.at }, now: now, calendar: london)
  }

  @Test func studyNeitherMarksANightNorStopsIt() {
    var log = nights([10, 11, 12, 13, 14, 15])
    // Study on at 9 am on the 17th, a tap at 2 pm: neither is Sleep's.
    log.append(line(date(2026, 11, 17, 9), .windowStart, active: [study], inWindow: false))
    log.append(line(date(2026, 11, 17, 14), .blockScreen, active: [study], inWindow: false))
    // Sleep didn't run on the 16th, and Study's morning wake doesn't fill it in.
    let home = week(state(), date(2026, 11, 17, 23, 30), log + nights([17]))
    #expect(home.bars.map(\.night).suffix(2) == [.missed, .stopped(0)])
    #expect(home.timesStopped == 0)
    #expect(home.nightsBlocked == 6)
  }

  @Test func unlockTapsAreNotStops() {
    var log = nights([11, 12, 13, 14, 15, 16])
    log.append(line(date(2026, 11, 16, 23), .blockScreen, active: [sleep]))
    log.append(line(date(2026, 11, 16, 23, 5), .doorAsked, active: [sleep]))
    log.append(line(date(2026, 11, 16, 23, 6), .doorAsked, active: [sleep]))
    let home = week(state(), date(2026, 11, 17, 9), log)
    #expect(home.bars.last?.night == .stopped(1))
    #expect(home.timesStopped == 1)
  }

  @Test func awayAndPausedNightsAreNamedNotCounted() {
    var log = nights([11, 12, 14, 16])
    log.append(line(date(2026, 11, 13, 22, 30), .windowStart, active: [], home: false))
    log.append(line(date(2026, 11, 15, 22, 30), .windowStart, active: [], entitled: false))
    let home = week(state(), date(2026, 11, 17, 9), log)
    #expect(
      home.bars.map(\.night) == [
        .missed, .stopped(0), .stopped(0), .away, .stopped(0), .off, .stopped(0),
      ])
    #expect(home.nightsBlocked == 4)
    #expect(home.nightsCounted == 5)
  }

  @Test func theLatestNightIsLastNightUntilTonightsBlockComesOn() {
    let log = nights(Array(10...16))
    let evening = week(state(), date(2026, 11, 17, 19), log)
    #expect(evening.bars.last?.night == .ahead)
    #expect(evening.bars.firstIndex(where: \.isLatest) == 5)
    let blocked = week(state(), date(2026, 11, 17, 23), log + nights([17]))
    #expect(blocked.bars.firstIndex(where: \.isLatest) == 6)
  }

  @Test func aBusyLogStillHoldsTheWholeWeek() {
    var log: [Transition] = []
    for day in 1...16 {
      for minute in 0..<30 {
        log.append(
          line(date(2026, 11, day, 9, minute), .windowStart, active: [study], inWindow: false))
      }
    }
    let home = week(state(), date(2026, 11, 17, 9), log + nights(Array(1...16)))
    #expect(home.bars.allSatisfy { $0.night == .stopped(0) })
    #expect(home.nightsBlocked == 7)
  }

  @Test func beforeTheFirstNightEveryNightIsAhead() {
    let home = week(state(setup: date(2026, 11, 17, 15)), date(2026, 11, 17, 19), [])
    #expect(home.bars.allSatisfy { $0.night == .ahead })
  }

  /// D67: the pauses and the day they come back, Monday, at noon when its night starts.
  @Test func thePausesAreAlwaysThere() {
    var s = state()
    s.nightSupply.spent = 1
    s.nightSupply.week = date(2026, 11, 16, 0)
    let home = week(s, date(2026, 11, 17, 15), [])
    #expect(
      home.supply
        == .init(
          left: 2, max: 3, refill: date(2026, 11, 23, 12), refillDay: "Monday", nightOfWeek: 2))
    #expect(home.unlocksLeft == nil)
    #expect(week(state(), date(2026, 11, 17, 15), []).supply.refillDay == nil)
  }

  /// "No pauses left" draws the pauses' week as nights, from Monday's: the nights gone, tonight and
  /// the nights still to come before they're back (#129).
  @Test func thePausesWeekIsSevenNightsFromMonday() {
    // Wednesday 18th, 11:40 pm: Monday's and Tuesday's nights ran, tonight's is on.
    let now = date(2026, 11, 18, 23, 40)
    let bars = HomeSnapshot.Supply.nights(
      state: state(), log: nights([16, 17, 18]), now: now, calendar: london)
    #expect(bars.count == 7)
    #expect(bars.first?.day == "Mon")
    #expect(bars.prefix(3).allSatisfy { $0.night == .stopped(0) })
    #expect(bars.dropFirst(3).allSatisfy { $0.night == .ahead })
  }

  /// With Screen Time off nothing blocked, whatever the engine thought: the night is named, not a
  /// blocked night and not a miss, and it still counts toward the free nights (#60).
  @Test func screenTimeOffNightsAreLoggedAsSuch() {
    var log = nights([11, 12, 13, 15, 16])
    var noAccess = line(date(2026, 11, 14, 22, 30), .windowStart, active: [sleep])
    noAccess.screenTime = false
    log.append(noAccess)
    let home = week(state(), date(2026, 11, 17, 9), log)
    #expect(home.bars.map(\.night)[4] == .noScreenTime)
    #expect(home.nightsBlocked == 5)
    #expect(home.nightsCounted == 6)
  }

  @Test func theEngineLogsScreenTimeAccess() {
    var s = setUp()
    _ = apply(.screenTime(false), &s, date(2026, 11, 17, 20))
    #expect(s.screenTimeAllowed == false)
    let effects = run(&s, date(2026, 11, 17, 23))
    #expect(effects.log?.screenTime == false)
  }
}
