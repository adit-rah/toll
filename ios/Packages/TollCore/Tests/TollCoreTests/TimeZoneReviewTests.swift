import Foundation
import Testing

@testable import TollCore

/// D148 after the independent review: each finding reproduced before its fix.
struct TimeZoneReviewTests {
  let sleep = BlockID("sleep")
  let tokyo = calendar("Asia/Tokyo")

  func state(_ window: TimeWindow = usual) -> DuskState {
    var s = setUp()
    s.blocks = [sleepBlock(window)]
    s.setupFinishedAt = date(2026, 11, 10, 9)
    s.trial.start = date(2026, 11, 10, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    return s
  }

  // MARK: 1. A night that continues a held lock

  /// The night 9:30 pm to 7 am, locked in Tokyo, the phone now in London. The Tokyo end is 10 pm
  /// London, inside London's night: with London's 9:30 pm wake missed, the wake at 10 pm
  /// continues the lock to 7 am London instead of lifting it for the night.
  @Test func aNightHereThatHoldsTheEndContinuesTheLock() {
    var s = state(TimeWindow(start: time(21, 30), end: time(7)))
    run(&s, date(2026, 11, 17, 21, 40, in: "Asia/Tokyo"), .windowStart, calendar: tokyo)
    let tokyoEnd = date(2026, 11, 18, 7, in: "Asia/Tokyo")
    #expect(tokyoEnd == date(2026, 11, 17, 22))
    run(&s, date(2026, 11, 17, 21), .foreground)
    #expect(s.runtime.active[sleep] == tokyoEnd)
    run(&s, tokyoEnd, .windowEnd)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
  }

  /// The same, with no wake at all until Dusk is opened at 1 am London.
  @Test func openedLaterTheNightHereStillLocks() {
    var s = state(TimeWindow(start: time(21, 30), end: time(7)))
    run(&s, date(2026, 11, 17, 21, 40, in: "Asia/Tokyo"), .windowStart, calendar: tokyo)
    run(&s, date(2026, 11, 17, 21), .foreground)
    run(&s, date(2026, 11, 18, 1), .foreground)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
  }

  // MARK: 2. Records after travelling east

  /// London's night of the 17th, then Tokyo from 8 am there, away all of Tokyo's 18th, as the
  /// engine logs it: the noon wake's line while it's held, and the line that ends it, are marked.
  func eastLog(through last: Date = .distantFuture) -> [Transition] {
    var s = state()
    var log: [Transition] = []
    func wake(_ at: Date, _ cause: ReconcileCause, _ calendar: Calendar = london) {
      guard at <= last else { return }
      if let line = run(&s, at, cause, calendar: calendar).log { log.append(line) }
    }
    wake(date(2026, 11, 17, 22, 30), .windowStart)
    wake(date(2026, 11, 17, 23, 1), .foreground, tokyo)
    wake(date(2026, 11, 18, 3, 1), .weekTurn, tokyo)
    wake(date(2026, 11, 18, 7), .windowEnd, tokyo)
    arrive(&s, homePlace, date(2026, 11, 18, 12), inside: false)
    wake(date(2026, 11, 18, 13, 30), .windowStart, tokyo)
    wake(date(2026, 11, 18, 22), .windowEnd, tokyo)
    return log
  }

  @Test func theEngineMarksALockHeldFromAnotherZone() {
    let log = eastLog()
    #expect(log.first?.heldElsewhere == nil)
    #expect(log.contains { $0.at == date(2026, 11, 18, 3, 1) && $0.heldElsewhere == [sleep] })
    #expect(log.contains { $0.at == date(2026, 11, 18, 7) && $0.heldElsewhere == [sleep] })
    #expect(log.last?.heldElsewhere == nil)
  }

  @Test func aHeldLocksLinesStayWithItsNight() throws {
    let nights = NightFacts.ended(
      log: eastLog(), sleep: sleepBlock(), since: date(2026, 11, 16, 9),
      now: date(2026, 11, 18, 23), calendar: tokyo)
    let first = try #require(nights.first { $0.night == nightKey(date(2026, 11, 17, 23), tokyo) })
    #expect(first.ran)
    #expect(first.locked == 8.5 * 3600)
    let second = try #require(
      nights.first { $0.night == nightKey(date(2026, 11, 18, 14), tokyo) })
    #expect(!second.ran)
    #expect(second.away)
  }

  /// While it's still held, its night isn't over, whatever Tokyo's hours say.
  @Test func aHeldLocksNightIsntEndedWhileItRuns() {
    let nights = NightFacts.ended(
      log: eastLog(through: date(2026, 11, 18, 3, 1)), sleep: sleepBlock(),
      since: date(2026, 11, 16, 9),
      now: date(2026, 11, 18, 3, 2), calendar: tokyo)
    #expect(!nights.contains { $0.night == nightKey(date(2026, 11, 17, 23), tokyo) })
  }

  /// The buffers' tally keeps the night as it began, not Tokyo's next one.
  @Test func theTallyDoesntGainTokyosNight() {
    var s = state()
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    run(&s, date(2026, 11, 18, 3, 1), .weekTurn, calendar: tokyo)
    #expect(s.isBlocking)
    #expect(!s.gap.tally.nights.contains(nightKey(date(2026, 11, 18, 3, 1), tokyo)))
  }

  // MARK: 3. What held mustn't keep

  /// A purchase refunded mid-lock lifts it at once, as in one zone (D130's Off runs nothing).
  @Test func aRefundMidLockLiftsAHeldLock() {
    var s = state()
    s.trial.start = date(2026, 10, 1, 9)
    run(&s, date(2026, 11, 17, 23), .windowStart)
    run(&s, date(2026, 11, 17, 23, 1), .foreground, calendar: tokyo)
    #expect(s.isBlocking)
    s.trial.purchased = false
    run(&s, date(2026, 11, 17, 23, 30), .entitlement, calendar: tokyo)
    #expect(!s.trial.entitled)
    #expect(!s.isBlocking)
  }

  /// A block begun before the free nights ended still runs to its end held (D141): only an end
  /// out of the free nights by more than the block's hours (a refund) isn't kept.
  @Test func aBlockBegunInTheFreeNightsIsStillHeld() {
    var s = state()
    s.runtime.active[sleep] = date(2026, 11, 18, 7)
    let now = date(2026, 11, 17, 23, 30)
    let block = s.lockBlocks[0]
    let ended = date(2026, 11, 17, 23)
    #expect(
      Engine.held(block, s, now: now, calendar: tokyo, freeUntil: ended) == date(2026, 11, 18, 7))
    #expect(Engine.held(block, s, now: now, calendar: tokyo, freeUntil: .distantPast) == nil)
  }

  /// After a restart the wall clock decides (D12). Set back from 2 am to 9:45 pm the evening
  /// before, the night's end is further than its hours: not held. The hour for daylight saving
  /// is only given when the night crosses a change.
  @Test func aClockSetBackAfterARestartGetsNoSpareHour() {
    var s = state()
    run(&s, date(2026, 11, 17, 23), .windowStart)
    let wall = date(2026, 11, 17, 21, 45)
    run(&s, wall, .foreground, monotonic: boot(wall, id: "after"))
    #expect(!s.isBlocking)
  }

  /// London's clocks go back that night, so it's nine and a half hours. Moved two minutes in
  /// to Paris, whose clocks go back the same night, the spare hour is given and the lock keeps its
  /// end, an hour after Paris's own.
  @Test func aNightWhoseZoneChangesItsClocksGetsTheSpareHour() {
    var s = state()
    run(&s, date(2026, 10, 24, 22, 31), .windowStart)
    run(&s, date(2026, 10, 24, 22, 33), .foreground, calendar: calendar("Europe/Paris"))
    #expect(s.runtime.active[sleep] == date(2026, 10, 25, 7))
  }

  // MARK: 4. The wake by the clock DeviceActivity runs by

  /// The clock 30 minutes ahead of real time: the wake is asked for by the clock, at the end
  /// plus 30 minutes, so it doesn't come before the anchored end.
  @Test func theWakeIsDatedByTheWallClock() {
    var s = state()
    run(&s, date(2026, 11, 17, 23), .windowStart)
    let real = date(2026, 11, 17, 23, 5)
    let wall = real.addingTimeInterval(1800)
    let effects = run(&s, wall, .foreground, monotonic: boot(wall, shift: 1800), calendar: tokyo)
    #expect(s.runtime.active[sleep] == date(2026, 11, 18, 7))
    #expect(effects.hold == date(2026, 11, 18, 7, 30))
  }
}
