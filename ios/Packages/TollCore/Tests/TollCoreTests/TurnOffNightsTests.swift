import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D141: the nights Dusk was turned off for are Off, as after the free nights: not missed, no
/// star, no free night used, the pauses untouched, no heads-up and no Dawn. Tonight says Dusk is
/// off and until when, with Turn on.
struct TurnOffNightsTests {
  let sleep = BlockID("sleep")

  /// Set up on Monday the 16th, in the free nights, home and at home; turned off at noon on
  /// Tuesday the 17th for tonight, so Tuesday's night is off and Dusk is back on at 7 am Wednesday.
  func offTonight(purchased: Bool = false) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = purchased
    s.screenTimeAllowed = true
    run(&s, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &s, date(2026, 11, 17, 12))
    return s
  }

  func line(_ at: Date, _ cause: ReconcileCause, on: Bool = false, inWindow: Bool = true)
    -> Transition
  {
    Transition(
      at: at, cause: cause, blockOn: on, changed: true, home: true, inWindow: inWindow,
      entitled: true, active: on ? [sleep] : [], screenTime: true)
  }

  /// Monday's night locked; Tuesday's night's wakes came while off and changed nothing.
  var log: [Transition] {
    [
      line(date(2026, 11, 16, 9), .edit, inWindow: false),
      line(date(2026, 11, 16, 22, 30), .windowStart, on: true),
      line(date(2026, 11, 17, 7), .windowEnd, inWindow: false),
      line(date(2026, 11, 17, 22, 30), .windowStart),
      line(date(2026, 11, 18, 7), .windowEnd, inWindow: false),
    ]
  }

  // MARK: The free nights

  @Test func noFreeNightIsUsed() {
    var s = offTonight()
    run(&s, date(2026, 11, 18, 9))
    // Monday's night was the first; Tuesday's doesn't count, so Wednesday's is the second.
    #expect(
      Trial.night(
        since: date(2026, 11, 16, 9), now: date(2026, 11, 18, 9), sleep: s.sleepBlock?.schedule,
        calendar: london, config: .defaults, off: s.offs) == 2)
    #expect(
      HomeSnapshot(state: s, log: log, now: date(2026, 11, 18, 9), calendar: london).pill?.night
        == 2)
    // The seventh free night ends a night later than it would have.
    run(&s, date(2026, 11, 23, 9))
    #expect(s.trial.entitled)
    run(&s, date(2026, 11, 24, 9))
    #expect(!s.trial.entitled)
  }

  /// A night under way when turned on counts, so turning off and on around the lock never keeps
  /// the free nights from running down.
  @Test func aNightTurnedOnPartwayCounts() {
    var s = offTonight()
    _ = apply(.turnOn, &s, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 17, 23), .edit)
    #expect(s.runtime.active[sleep] != nil)
    run(&s, date(2026, 11, 18, 9))
    #expect(
      Trial.nightsEnded(
        since: date(2026, 11, 16, 9), now: date(2026, 11, 18, 9), sleep: s.sleepBlock?.schedule,
        calendar: london, off: s.offs) == 2)
  }

  @Test func theFreeNightsDotsSkipIt() throws {
    var s = offTonight()
    run(&s, date(2026, 11, 18, 9))
    let free = try #require(
      FreeNights(state: s, log: log, now: date(2026, 11, 18, 9), calendar: london))
    #expect(free.bars.count == 7)
    #expect(!free.bars.contains { $0.key == date(2026, 11, 17, 0) })
  }

  // MARK: The night

  @Test func theNightIsOffNotMissed() throws {
    var s = offTonight(purchased: true)
    run(&s, date(2026, 11, 18, 9))
    let home = HomeSnapshot(state: s, log: log, now: date(2026, 11, 18, 9), calendar: london)
    #expect(home.band.card != .missedNight)
    #expect(home.lastNight == nil)
    let tuesday = try #require(home.bars.first { $0.key == date(2026, 11, 17, 0) })
    #expect(tuesday.night == .off)
    #expect(home.bars.first { $0.key == date(2026, 11, 16, 0) }?.night == .stopped(0))
  }

  /// Even with no line in the night, as when the phone was off all night.
  @Test func offWithoutALineOfItsOwn() throws {
    var s = offTonight(purchased: true)
    run(&s, date(2026, 11, 18, 9))
    let quiet = Array(log.prefix(3))
    let home = HomeSnapshot(state: s, log: quiet, now: date(2026, 11, 18, 9), calendar: london)
    #expect(home.band.card != .missedNight)
    #expect(home.bars.first { $0.key == date(2026, 11, 17, 0) }?.night == .off)
  }

  /// The record says Off (`dusk.paused`, D74's name for it), and Your sleep leaves it out.
  @Test func theRecordSaysOff() throws {
    var s = offTonight(purchased: true)
    run(&s, date(2026, 11, 18, 9))
    let nights = NightFacts.ended(
      log: log, sleep: try #require(s.sleepBlock), since: s.setupFinishedAt,
      now: date(2026, 11, 18, 9), calendar: london, off: s.offs)
    #expect(nights.map(\.paused) == [false, true])
    let past = PastNight.merged(
      history: [], state: s, log: log, now: date(2026, 11, 18, 9), calendar: london)
    #expect(past.map(\.off) == [false, true])
    let line = try #require(
      NightRecordLine.encode(nights[1], calendar: london, model: stamp))
    let read = try #require(NightRecordLine.past(line, calendar: london))
    #expect(read.off)
    #expect(!read.ran)
  }

  /// No star: the sky counts nights that ran.
  @Test func noStar() {
    var s = offTonight(purchased: true)
    run(&s, date(2026, 11, 18, 9))
    let ran = NightsRan.keys(
      state: s, log: log, history: [], now: date(2026, 11, 18, 9), calendar: london)
    #expect(ran == [date(2026, 11, 16, 0)])
  }

  /// The pauses are as they were: nothing spent, and Monday brings them back as ever.
  @Test func pausesUntouched() {
    var s = offTonight(purchased: true)
    let before = s.supplies
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 23)) != nil)
    run(&s, date(2026, 11, 18, 9))
    #expect(s.supplies == before)
  }

  // MARK: Heads-up and Dawn

  @Test func noHeadsUpForANightWhileOff() {
    let s = offTonight(purchased: true)
    let plan = HeadsUp.schedule(
      s, screenTime: true, permission: .allowed, now: date(2026, 11, 17, 12), calendar: london)
    // Tonight's is gone; the week after it is planned, so the night after locks with its own.
    #expect(plan.first?.start == date(2026, 11, 18, 22, 30))
    #expect(plan.count == TollConfig.defaults.headsUp.nightsAhead)
    var week = offTonight(purchased: true)
    _ = apply(.turnOff(.week), &week, date(2026, 11, 17, 12))
    let after = HeadsUp.schedule(
      week, screenTime: true, permission: .allowed, now: date(2026, 11, 17, 12), calendar: london)
    // Seven nights off, Tuesday to Monday: the next Tuesday's is the first.
    #expect(after.first?.start == date(2026, 11, 24, 22, 30))
    var always = offTonight(purchased: true)
    _ = apply(.turnOff(.untilOn), &always, date(2026, 11, 17, 12))
    #expect(
      HeadsUp.schedule(
        always, screenTime: true, permission: .allowed, now: date(2026, 11, 17, 12),
        calendar: london
      ).isEmpty)
  }

  @Test func noDawn() {
    var s = offTonight(purchased: true)
    s.dawn = Dawn(on: true, reminder: true)
    let reminders = DawnReminder.schedule(
      s, oled: true, permission: .allowed, now: date(2026, 11, 17, 12), calendar: london)
    #expect(reminders.first?.at == date(2026, 11, 18, 22, 30))
    run(&s, date(2026, 11, 17, 23), .windowStart)
    #expect(
      DawnRules.offer(s, now: date(2026, 11, 17, 23), calendar: london, oled: true, running: false)
        == nil)
  }

  // MARK: Tonight, the strip and Blocks

  @Test func tonightSaysOffAndUntilWhen() {
    var s = offTonight(purchased: true)
    run(&s, date(2026, 11, 17, 20))
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 20), calendar: london)
    guard case .turnedOff(let until, let detail) = home.hero else {
      Issue.record("not off: \(home.hero)")
      return
    }
    #expect(until == date(2026, 11, 18, 7))
    #expect(detail.hasPrefix("Back on tomorrow at"))
    #expect(home.eyebrow == "Dusk is off")
    #expect(home.hero.offersTurnOn)
    // Nothing is offered while off.
    #expect(home.band.card == nil)
    #expect(home.timeline?.segments.first { $0.block == sleep }?.state == .off)
    let rows = BlocksSnapshot.row(
      s.blocks[0], state: s, now: date(2026, 11, 17, 20), calendar: london)
    #expect(rows.state == .off)

    var always = s
    _ = apply(.turnOff(.untilOn), &always, date(2026, 11, 17, 20))
    let waits = HomeSnapshot(state: always, log: [], now: date(2026, 11, 17, 20), calendar: london)
    #expect(waits.hero == .turnedOff(until: nil, detail: "Until you turn it on"))
  }

  /// The morning after a night that ran, turned off: last night's card stays to review.
  @Test func lastNightStaysToReview() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    run(&s, date(2026, 11, 17, 8))
    _ = apply(.turnOff(.week), &s, date(2026, 11, 17, 8))
    let home = HomeSnapshot(
      state: s, log: Array(log.prefix(3)), now: date(2026, 11, 17, 8, 10), calendar: london)
    #expect(home.lastNight != nil)
    #expect(home.band.hasLastNight)
  }

  @Test func settingsRowSaysOff() {
    let s = offTonight(purchased: true)
    #expect(
      TurnOffRules.row(s, now: date(2026, 11, 17, 13), calendar: london)
        == .off(until: date(2026, 11, 18, 7)))
  }
}
