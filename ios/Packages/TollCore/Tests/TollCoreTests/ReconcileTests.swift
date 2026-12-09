import Foundation
import Testing

@testable import TollCore

/// B-1 to B-5 for the Sleep block, against every kind of missed or odd event (spec §11).
struct ReconcileTests {
  let sleepID = BlockID("sleep")

  @Test func homeInWindowEntitledIsOn() {
    var s = setUp()
    let effects = run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(s.isBlocking)
    #expect(s.runtime.active[sleepID] == date(2026, 11, 18, 7))
    #expect(effects.log?.changed == true)
    #expect(effects.log?.cause == .windowStart)
    #expect(effects.shield.selections == [Data([1])])
  }

  @Test(arguments: [(Bool?.some(false), true), (nil, true), (true, false)])
  func anyMissingPartIsOff(home: Bool?, entitled: Bool) {
    var s = setUp(home: home)
    s.trial.start = entitled ? nil : date(2026, 10, 1, 12)
    let effects = run(&s, date(2026, 11, 17, 23))
    #expect(!s.isBlocking)
    #expect(effects.shield.isOff)
  }

  @Test func arriveLeaveAndReturnMidWindow() {
    var s = setUp(home: false)
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
    arrive(&s, homePlace, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 17, 23), .arrived)
    #expect(s.isBlocking)
    arrive(&s, homePlace, date(2026, 11, 18, 1), inside: false)
    run(&s, date(2026, 11, 18, 1), .left)
    #expect(!s.isBlocking)
    arrive(&s, homePlace, date(2026, 11, 18, 2))
    run(&s, date(2026, 11, 18, 2), .arrived)
    #expect(s.isBlocking)
  }

  @Test func missedWindowEndIsLiftedByTheNextWake() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    let effects = run(&s, date(2026, 11, 18, 9, 40), .launch)
    #expect(!s.isBlocking)
    #expect(effects.log?.blockOn == false)
  }

  @Test func restartMidWindowKeepsTheBlock() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 18, 2), .launch, monotonic: boot(date(2026, 11, 18, 2), id: "next"))
    #expect(s.isBlocking)
  }

  @Test func clockSetForwardDoesNotEndTheNight() {
    var s = setUp()
    let real = date(2026, 11, 17, 23)
    run(&s, real)
    run(&s, date(2026, 11, 18, 7, 5), monotonic: boot(real.addingTimeInterval(60)))
    #expect(s.isBlocking)
  }

  @Test func clockSetBackCannotHoldTheBlockPastTheMorning() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 18, 6), monotonic: boot(date(2026, 11, 18, 7, 5)))
    #expect(!s.isBlocking)
  }

  /// D130: with nothing on, the clock set to tomorrow morning, Dusk opened, then the clock set back:
  /// tonight still locks, since its start isn't before an end the phone never reached.
  @Test func clockSetForwardAndBackCannotSkipTonight() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 15))
    run(&s, date(2026, 11, 18, 8), .launch, monotonic: boot(date(2026, 11, 17, 15, 5)))
    #expect(s.runtime.lastEnd[BlockID("sleep")] == date(2026, 11, 17, 7))
    run(&s, date(2026, 11, 17, 15, 10), .launch, monotonic: boot(date(2026, 11, 17, 15, 10)))
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(s.isBlocking)
  }

  /// A block that starts while the clock is ahead takes its anchor then, as every block does (D12):
  /// the anchor kept from before the change must not hold it past its end (B-4).
  @Test func aNightStartedWithTheClockAheadStillEndsOnTime() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 20))
    // Two hours ahead from 8:45 pm: it reads 10:45 pm, inside the night.
    run(&s, date(2026, 11, 17, 22, 45), monotonic: boot(date(2026, 11, 17, 20, 45)))
    #expect(s.isBlocking)
    // At 7:00 am by the clock (5:00 am since the anchor), the night ends.
    run(&s, date(2026, 11, 18, 7), .windowEnd, monotonic: boot(date(2026, 11, 18, 5)))
    #expect(!s.isBlocking)
  }

  /// A clock a few minutes out is not a jump: night ends are noted as ever.
  @Test func driftIsNotAJump() {
    var s = setUp(home: false)
    run(&s, date(2026, 11, 17, 6, 55))
    run(&s, date(2026, 11, 17, 7, 2), .windowEnd, monotonic: boot(date(2026, 11, 17, 6, 58)))
    #expect(s.runtime.lastEnd[BlockID("sleep")] == date(2026, 11, 17, 7))
  }

  @Test func clockSetBackAfterTheMorningDoesNotBlockAgain() {
    var s = setUp()
    run(&s, date(2026, 11, 18, 7, 5))
    run(&s, date(2026, 11, 18, 6, 55), monotonic: boot(date(2026, 11, 18, 7, 6)))
    #expect(!s.isBlocking)
  }

  @Test func flyingWestAfterTheMorningDoesNotBlockAgain() {
    var s = setUp()
    run(&s, date(2026, 11, 18, 7, 5))
    run(&s, date(2026, 11, 18, 12, 30), calendar: calendar("America/Los_Angeles"))
    #expect(!s.isBlocking)
  }

  @Test func setupInsideTonightsWindowBlocksTonight() {
    var s = DuskState()
    #expect(
      apply(
        .finishSetup(sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 17, 23)), &s,
        date(2026, 11, 17, 23))
        == nil)
    arrive(&s, homePlace, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 17, 23, 15), .edit)
    #expect(s.isBlocking)
  }

  @Test func editDuringBlockWaitsUntilItEnds() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    var later = sleepBlock(TimeWindow(start: time(23, 30), end: time(8)))
    later.name = "Sleep"
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.pending[sleepID] == .saveEdit(later))
    #expect(s.sleepBlock?.schedule == .everyDay(usual))
    run(&s, date(2026, 11, 18, 1), .edit)
    #expect(s.isBlocking)
    run(&s, date(2026, 11, 18, 7), .windowEnd)
    #expect(!s.isBlocking)
    #expect(s.sleepBlock == later)
    #expect(s.pending.isEmpty)
  }

  @Test func editOutsideBlockAppliesAtOnce() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 15))
    let early = sleepBlock(TimeWindow(start: time(14), end: time(22)))
    #expect(apply(.saveBlock(early), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.pending.isEmpty)
    run(&s, date(2026, 11, 17, 15), .edit)
    #expect(s.isBlocking)
  }

  @Test func movingHomeForgetsPresence() {
    var s = setUp()
    var moved = homePlace
    moved.latitude = 0
    #expect(apply(.savePlace(moved), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.presence[homePlace.id] == nil)
    run(&s, date(2026, 11, 17, 23))
    #expect(!s.isBlocking)
  }

  @Test func renamingHomeKeepsPresence() {
    var s = setUp()
    var renamed = homePlace
    renamed.name = "Flat"
    #expect(apply(.savePlace(renamed), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.presence[homePlace.id] != nil)
  }

  @Test func movingHomeDuringTheBlockWaits() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    var moved = homePlace
    moved.latitude = 0
    #expect(apply(.savePlace(moved), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.place(homePlace.id) == homePlace)
    run(&s, date(2026, 11, 18, 7), .windowEnd)
    #expect(s.place(homePlace.id) == moved)
  }

  @Test func quietWakesWriteNoLineUnlessSomethingChanged() {
    var s = setUp()
    #expect(run(&s, date(2026, 11, 17, 15), .foreground).log == nil)
    #expect(run(&s, date(2026, 11, 17, 15), .sweepStart).log?.changed == false)
    #expect(run(&s, date(2026, 11, 17, 23), .foreground).log?.changed == true)
  }

  @Test func withoutLocationTheHoursAloneDecide() {
    var s = setUp(home: false)
    s.location = .scheduleOnly
    let effects = run(&s, date(2026, 11, 17, 23), .permission)
    #expect(s.isBlocking)
    #expect(effects.places.isEmpty)
    run(&s, date(2026, 11, 18, 7), .windowEnd)
    #expect(!s.isBlocking)
  }

  @Test func locationBackInUseNeedsHomeAgain() {
    var s = setUp(home: false)
    s.location = .scheduleOnly
    run(&s, date(2026, 11, 17, 23))
    s.location = .places
    run(&s, date(2026, 11, 17, 23, 5), .permission)
    #expect(!s.isBlocking)
  }

  /// The monitor's wakes hand over the windows only when they changed: starting a schedule inside its
  /// interval wakes the monitor again.
  @Test func windowsAreScheduledOnceUntilTheyChange() {
    var s = setUp()
    #expect(run(&s, date(2026, 11, 17, 15), .edit).windows == [usual])
    #expect(run(&s, date(2026, 11, 17, 16), .sweepStart).windows == nil)
    #expect(run(&s, date(2026, 11, 17, 16), .weekTurn).windows == nil)
  }

  /// D130: the app's launch and foreground hand them over every time, so the adapter can put back
  /// what iOS dropped though the hours didn't change.
  @Test func theAppChecksTheSchedulesEveryTime() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 15), .edit)
    #expect(run(&s, date(2026, 11, 17, 16), .launch).windows == [usual])
    #expect(run(&s, date(2026, 11, 17, 17), .foreground).windows == [usual])
  }
}

extension DuskState.PendingEdit {
  static func saveEdit(_ block: Block) -> Self { .save(block) }
}
