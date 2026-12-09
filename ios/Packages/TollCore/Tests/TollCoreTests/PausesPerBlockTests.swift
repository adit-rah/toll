import Foundation
import Testing

@testable import TollCore

/// Each block's own pauses (D136): its own supply, count, wait and minutes, and a pause lifts only
/// its block's shield. Overlapping blocks where only one is paused. 17 Nov 2026 is a Tuesday.
struct PausesPerBlockTests {
  let config = TollConfig.defaults
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  /// The night and Late (10 pm to 11:30 pm, anywhere, apps 3), both on at 11 pm.
  func overlapping(apps: Data = Data([3])) -> DuskState {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: apps))
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  func paused(_ s: inout DuskState, _ block: BlockID, at now: Date) {
    #expect(apply(.startDoor(block), &s, now) == nil)
    run(&s, now.addingTimeInterval(60), .doorStart)
  }

  func left(_ s: DuskState, _ id: BlockID, _ now: Date) -> Int {
    s.block(id).map { s.pausesLeft($0, now: now, calendar: london, config: config) } ?? -1
  }

  @Test func pausingLateLeavesTheNightLocked() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23))
    let now = date(2026, 11, 17, 23, 2)
    let effects = run(&s, now)
    #expect(effects.shield.stores == [Data([1]), nil])
    #expect(s.isPaused(late) && !s.isPaused(sleep))
    #expect(left(s, late, now) == 2)
    #expect(left(s, sleep, now) == 3)
    let home = HomeSnapshot(state: s, log: [], now: now, calendar: london)
    guard case .blocked = home.hero else {
      Issue.record("The night stays locked: \(home.hero)")
      return
    }
    #expect(home.otherBlock?.text.hasPrefix("Late paused until 11:11") == true)
    #expect(home.otherBlock?.action == .lockAgain)
    #expect(home.otherBlock?.paused == true)
    #expect(home.otherBlock?.supply?.left == 2)
    #expect(home.unlocksLeft == 3)
  }

  /// An app both blocks hold stays blocked while only one of them is paused.
  @Test func anAppInBothStaysBlocked() {
    var s = overlapping(apps: Data([1]))
    paused(&s, late, at: date(2026, 11, 17, 23))
    #expect(run(&s, date(2026, 11, 17, 23, 2)).shield.selections == [Data([1])])
    var night = overlapping(apps: Data([1]))
    paused(&night, sleep, at: date(2026, 11, 17, 23))
    #expect(run(&night, date(2026, 11, 17, 23, 2)).shield.selections == [Data([1])])
  }

  @Test func pausingTheNightLeavesLateLocked() {
    var s = overlapping()
    paused(&s, sleep, at: date(2026, 11, 17, 23))
    let now = date(2026, 11, 17, 23, 2)
    #expect(run(&s, now).shield.stores == [nil, Data([3])])
    let home = HomeSnapshot(state: s, log: [], now: now, calendar: london)
    guard case .paused = home.hero else {
      Issue.record("The night's own pause: \(home.hero)")
      return
    }
    // One at a time (D-7): Late shows its count and no Pause while the night's is open.
    #expect(home.otherBlock?.text.hasPrefix("Late on until 11:30") == true)
    #expect(home.otherBlock?.action == nil)
    #expect(home.otherBlock?.supply?.left == 3)
    #expect(apply(.startDoor(late), &s, now) == .door(.alreadyOpen))
  }

  /// Late's end closes Late's pause; the night, never paused, stays on.
  @Test func aPauseEndsWithItsOwnBlock() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23, 25))
    let effects = run(&s, date(2026, 11, 17, 23, 30), .windowEnd)
    #expect(s.door == nil)
    #expect(s.runtime.active[sleep] != nil)
    #expect(effects.shield.stores == [Data([1]), nil])
    #expect(effects.door == .stop)
  }

  @Test func lockAgainReturnsThePauseToItsBlock() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23))
    #expect(apply(.lockDoor, &s, date(2026, 11, 17, 23, 2)) == nil)
    let effects = run(&s, date(2026, 11, 17, 23, 2), .doorLocked)
    #expect(left(s, late, date(2026, 11, 17, 23, 2)) == 3)
    #expect(s.supply(late).used == 0)
    #expect(effects.shield.stores == [Data([1]), Data([3])])
  }

  /// The block screen and Tonight's line ask for a block; the sheet's Pause starts that one.
  @Test func thePauseIsForTheBlockItWasAskedFor() {
    var s = overlapping()
    #expect(apply(.askDoor(date(2026, 11, 17, 23), block: late), &s, date(2026, 11, 17, 23)) == nil)
    let choice = PauseChoice(state: s, now: date(2026, 11, 17, 23), calendar: london)
    #expect(choice.options.map(\.id) == [sleep, late])
    #expect(choice.chosen?.id == late)
    #expect(choice.offersChoice(s))
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.door?.block == late)
    #expect(s.doorAskedFor == nil)
    // Asked for nothing, the night first.
    var night = overlapping()
    #expect(
      PauseChoice(state: night, now: date(2026, 11, 17, 23), calendar: london).chosen?.id == sleep)
    #expect(apply(.startDoor(), &night, date(2026, 11, 17, 23)) == nil)
    #expect(night.door?.block == sleep)
  }

  /// The night set to none (D136): no pause from anywhere, and the block screen says why.
  @Test func aBlockWithNoPausesOffersNone() {
    var s = overlapping()
    s.blocks[0].pauses.weekly = 0
    #expect(apply(.startDoor(sleep), &s, date(2026, 11, 17, 23)) == .door(.noPauses))
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(!text.offersDoor)
    #expect(text.unlocksMax == 0)
    #expect(text.subtitle == "This app is blocked for the night. No pauses for this block.")
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 23), calendar: london)
    #expect(home.supply.max == 0)
    #expect(home.unlocksLeft == 0)
    let choice = PauseChoice(state: s, now: date(2026, 11, 17, 23), calendar: london)
    #expect(choice.options.map(\.id) == [late])
    // Asked for nothing, the block that allows them.
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.door?.block == late)
  }

  /// A day block's own count, wait and length; at its count, none left for it alone.
  @Test func aDayBlockHasItsOwnWaitLengthAndCount() throws {
    var s = setUp(home: false)
    s.places.append(libraryPlace)
    var study = studyBlock()
    study.pauses = Block.Pauses(weekly: 2, waitSeconds: 120, minutes: 15)
    s.blocks.append(study)
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 10))
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 10)) == nil)
    #expect(s.door?.waitEndsAt == date(2026, 11, 17, 10, 2))
    run(&s, date(2026, 11, 17, 10, 2), .doorStart)
    #expect(s.door?.expiresAt == date(2026, 11, 17, 10, 17))
    #expect(DoorRules.intervalMinutes(try #require(s.door), config: config) == 20)
    run(&s, date(2026, 11, 17, 10, 17), .doorEnd)
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 11)) == nil)
    run(&s, date(2026, 11, 17, 11, 2), .doorStart)
    run(&s, date(2026, 11, 17, 11, 17), .doorEnd)
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 12)) == .door(.noneLeft))
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 12), calendar: london)
    #expect(home.otherBlock?.supply?.left == 0)
    // At 0, Pause is absent, not dimmed.
    #expect(home.otherBlock?.action == nil)
    #expect(s.nightSupply.spent == 0)
    // Each block's week turns at Monday noon.
    #expect(left(s, BlockID("study"), date(2026, 11, 23, 12)) == 2)
  }

  /// The night's count is the person's; its wait and minutes stay the config's.
  @Test func theNightKeepsTheConfigsWaitAndLength() {
    var s = overlapping()
    s.blocks[0].pauses = Block.Pauses(weekly: 5, waitSeconds: 300, minutes: 30)
    #expect(apply(.startDoor(sleep), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.door?.waitEndsAt == date(2026, 11, 17, 23, 1))
    #expect(s.door?.minutes == 10)
    #expect(
      HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 23), calendar: london)
        .supply.max == 5)
  }

  /// Saving fits the numbers to the config's ranges and choices; the night keeps only its count.
  @Test func savingFitsThePauses() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 15))
    var study = BlockDraft.new(.study)
    study.apps = Data([2])
    study.appCount = 1
    study.pauses = Block.Pauses(weekly: 99, waitSeconds: 45, minutes: 30)
    #expect(apply(.saveBlock(study), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.block(study.id)?.pauses == Block.Pauses(weekly: 7, waitSeconds: 60, minutes: 30))
    var night = sleepBlock()
    night.pauses = Block.Pauses(weekly: 0, waitSeconds: 300, minutes: 5)
    #expect(apply(.saveBlock(night), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.sleepBlock?.pauses == Block.Pauses(weekly: 0, waitSeconds: 60, minutes: 10))
  }

  /// B-3: a change to the count while the block is on waits for its end, loosening included.
  @Test func aChangeWhileOnWaitsForTheEnd() {
    var s = overlapping()
    s.blocks[0].pauses.weekly = 0
    var more = s.blocks[0]
    more.pauses.weekly = 5
    #expect(apply(.saveBlock(more), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.sleepBlock?.pauses.weekly == 0)
    #expect(apply(.startDoor(sleep), &s, date(2026, 11, 17, 23)) == .door(.noPauses))
    run(&s, date(2026, 11, 18, 7, 1), .sweepStart)
    #expect(s.sleepBlock?.pauses.weekly == 5)
  }

  /// A day block's pause in the night's buffer before sleep never counts against the night's
  /// buffer week; the night's own does (D76, D136).
  @Test func aDayBlocksPauseNeverMovesTheNight() {
    func installed() -> DuskState {
      var s = setUp()
      _ = apply(
        .finishSetup(
          sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 16, 15), fit: d76),
        &s, date(2026, 11, 16, 15))
      s.trial.purchased = true
      s.blocks.append(
        Block(
          id: late, name: "Late", kind: .other, place: nil,
          schedule: .everyDay(TimeWindow(start: time(21), end: time(23))), apps: Data([3])))
      run(&s, date(2026, 11, 17, 22, 20))
      return s
    }
    var day = installed()
    #expect(day.runtime.active[sleep] != nil)
    paused(&day, late, at: date(2026, 11, 17, 22, 20))
    #expect(day.door?.phase == .open)
    #expect(day.gap.tally.pausesInGap == 0)
    var night = installed()
    paused(&night, sleep, at: date(2026, 11, 17, 22, 20))
    #expect(night.gap.tally.pausesInGap == 1)
  }

  /// The night's record and its bar count only the night's own pauses: Late's, under the night,
  /// is no open stretch in it.
  @Test func theNightsRecordCountsOnlyItsOwnPauses() throws {
    var s = overlapping()
    var log: [Transition] = []
    func step(_ now: Date, _ cause: ReconcileCause = .foreground) {
      if let line = run(&s, now, cause).log { log.append(line) }
    }
    step(date(2026, 11, 17, 22, 15), .windowStart)
    #expect(apply(.startDoor(late), &s, date(2026, 11, 17, 23)) == nil)
    step(date(2026, 11, 17, 23), .doorChosen)
    step(date(2026, 11, 17, 23, 1), .doorStart)
    step(date(2026, 11, 17, 23, 11), .doorEnd)
    step(date(2026, 11, 18, 7, 1), .windowEnd)
    #expect(log.contains { $0.door == .open && $0.doorBlock == late })
    let stretches = Morning.stretches(
      log, sleep: try #require(s.sleepBlock), until: date(2026, 11, 18, 7))
    #expect(stretches.count == 1)
    #expect(stretches.allSatisfy { !$0.paused })
    let facts = NightFacts.ended(
      log: log, sleep: try #require(s.sleepBlock), since: date(2026, 11, 16, 12),
      now: date(2026, 11, 18, 12), calendar: london)
    #expect(facts.last?.unlocksUsed == 0)
    #expect(facts.last?.waits == 0)
  }

  /// The block screen shows the block whose shield is up: not one that's paused, the night first.
  @Test func theBlockScreenNamesTheBlockStillUp() {
    var s = overlapping(apps: Data([1]))
    #expect(s.shownBlock(naming: [sleep, late])?.id == sleep)
    paused(&s, sleep, at: date(2026, 11, 17, 23))
    #expect(s.shownBlock(naming: [sleep, late])?.id == late)
    #expect(s.shownBlock(naming: [])?.id == late)
  }

  /// The sheet and the editor say the block's own numbers; the night's wait stays in seconds.
  @Test func theWordsFollowTheBlock() {
    #expect(Copy.Door.question(minutes: 10) == "Pause the night for 10 minutes?")
    #expect(Copy.Door.question(minutes: 15, block: "Study") == "Pause Study for 15 minutes?")
    #expect(
      Copy.Door.waitFirst(seconds: 60) == "You wait 60 seconds first. Cancelling costs nothing.")
    #expect(Copy.Door.waitFirst(seconds: 120).hasPrefix("You wait 2 minutes first."))
    #expect(Copy.Blocks.pausesCount(0) == "None")
    #expect(
      Copy.Door.opensUntilThen("Study", othersOn: true)
        == "Apps blocked during Study are open until then. Other blocks stay on.")
  }
}
