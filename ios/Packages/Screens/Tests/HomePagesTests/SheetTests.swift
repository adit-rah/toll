import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct SheetTests {
  typealias State = TonightSheets.State

  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    TonightSheets.tap(input, on: page, &state, now)
  }

  @Test func lockingEarlyIsThePicture() {
    let page = sheet(.lockNow, at(18, 20))
    #expect(page.title?.text == "Lock your apps now?")
    #expect(page.lead?.text.plain == "6 apps, until 7:00 am.")
    #expect(page.wayOut == .back && page.skyLight == .standing(0.8))
    #expect(page.buttons == ["Lock apps now"] && page.parts.isEmpty)
  }

  @Test func lockingIsNeverSentTwice() {
    var state = State()
    let now = at(20, 0)
    #expect(
      Self.tap(.tap("lock"), on: .lockNow, &state, now)
        == [.send(.lock(.lockNow(from: .app))), .go(.goodnight)])
    #expect(Self.tap(.tap("lock"), on: .lockNow, &state, now) == [.go(.goodnight)])
    #expect(sheet(.lockNow, now, state).main?.enabled == false)
  }

  @Test func aClockSetBackNeverLeavesAButtonGrey() {
    var state = State()
    _ = Self.tap(.tap("lock"), on: .lockNow, &state, at(20, 0))
    #expect(sheet(.lockNow, at(20, 0), state).main?.enabled == false)
    #expect(sheet(.lockNow, at(19, 40), state).main?.enabled == true)
  }

  @Test func onceAppsAreLockedThePageOffersNoSecondLock() {
    let page = sheet(.lockNow, at(23, 30, state: .locked(Locked(since: moment(23, 10)))))
    #expect(page.title?.text == "Your apps are already locked.")
    #expect(page.main == nil)
  }

  @Test func goodnightSaysLockedAndUndoTakesItBack() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockNow(from: .app), at: moment(22, 30))
    let now = snapshot(lock, at(22, 30))
    let page = sheet(.goodnight, now)
    #expect(page.title?.text == "Goodnight.")
    #expect(page.lead?.text.plain == "Apps locked until 7:00 am.")
    #expect(page.wayOut == .anywhere(Phrase("Tap anywhere to close")))
    let until = now.now.addingTimeInterval(10)
    #expect(page.parts == [.undo(id: "undo", Phrase("Undo"), until: until)])
    var state = State()
    #expect(
      Self.tap(.tap("undo"), on: .goodnight, &state, now)
        == [.send(.lock(.undo(from: .app))), .close])
    #expect(Self.tap(.tap("undo"), on: .goodnight, &state, now) == [.close])
    #expect(Self.tap(.leftAlone, on: .goodnight, &state, now) == [.fade])
  }

  /// "Lock now" was tapped where it was still on show. The lock takes it, and apps stay open.
  @Test func whileAppsAreHeldOpenNothingSaysTheyLocked() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.unlockForHelp, at: moment(22, 40))
    let answer = await lock.send(.lockNow(from: .widget), at: moment(22, 41))
    let now = snapshot(lock, at(22, 41))
    guard case .done(let status) = answer, case .unlocked = status.state else {
      Issue.record("\(answer)")
      return
    }
    #expect(sheet(.goodnight, now).title?.text == "Not locked")
    #expect(sheet(.goodnight, now).lead?.text == TonightWords().appsAreUnlocked.text)
    #expect(sheet(.lockNow, now).title?.text == "Not locked")
    #expect(!home(now).texts.contains { $0.contains("Apps locked") })
  }

  @Test func aRefusalIsSaidAndNothingClaimsALock() {
    var now = at(22, 30)
    now.facts[.lockRefused] = Fact(.tooEarly, source: .told, asOf: now.now)
    let page = sheet(.goodnight, now)
    #expect(page.title?.text == "Not locked")
    #expect(page.lead?.text == TonightWords().refusal(.tooEarly).text)
    #expect(home(now).texts.contains(TonightWords().refusal(.tooEarly).text.plain))
  }

  // MARK: Sleeping in the day

  @Test func aLockStartingInTheDayAsksFirst() {
    var state = State()
    let now = at(17, 30)
    #expect(Self.tap(.tap("lock"), on: .lockNow, &state, now) == [.go(.sleepInDay)])
    let page = sheet(.sleepInDay, now)
    #expect(page.title?.text == "Do you usually sleep in the day?")
    #expect(Self.tap(.choose("sleep", "no"), on: .sleepInDay, &state, now) == [.close])
    #expect(
      Self.tap(.choose("sleep", "yes"), on: .sleepInDay, &state, now)
        == [.send(.lock(.lockNow(from: .app))), .go(.goodnight)])
  }

  @Test func someoneWhoseUsualLockIsInTheDayIsntAskedAgain() {
    var state = State()
    let now = at(7, 0, People.shiftWorker)
    #expect(
      Self.tap(.tap("lock"), on: .lockNow, &state, now).first
        == .send(.lock(.lockNow(from: .app))))
  }

  // MARK: Later, and not at all

  @Test func lockingLaterIsThePicture() {
    let page = sheet(.lockLater, at(23, 0))
    guard case .choices(_, let choices, _, _) = page.parts.first else {
      Issue.record("no choices")
      return
    }
    #expect(
      choices.map(\.name.text.plain) == [
        "10 minutes later", "30 minutes later",
      ])
    #expect(choices.map { $0.detail?.text.plain ?? "" } == ["At 11:20 pm", "At 11:40 pm"])
    #expect(page.rows.map(\.name.text) == ["Choose a time", "Skip tonight"])
    #expect(page.rows.first?.end == .opens(Phrase("Up to 2\u{a0}hours later")))
    #expect(page.lead?.text.plain == "Apps lock at 11:10 pm.")
    #expect(page.main?.label.text.plain == "Keep 11:10 pm")
    #expect(page.wayOut == .back)
    var state = State()
    let now = at(23, 0)
    #expect(Self.tap(.tap("choose"), on: .lockLater, &state, now) == [.go(.lockLaterTime)])
    #expect(Self.tap(.tap("skip"), on: .lockLater, &state, now) == [.go(.skipTonight)])
    #expect(Self.tap(.tap("close"), on: .lockLater, &state, now) == [.close])
  }

  @Test func laterNeverGoesPastTwoHoursAfterTheUsualTime() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockLater(moment(23, 50)), at: moment(22, 0))
    let now = snapshot(lock, at(22, 0))
    var state = State()
    #expect(Self.tap(.time("time", TimeOfDay(3, 0)), on: .lockLaterTime, &state, now) == [])
    // Past two hours after the usual 11:10: the wheel stays where it was put, and can't be saved.
    #expect(sheet(.lockLaterTime, now, state).main?.enabled == false)
    #expect(Self.tap(.tap("save"), on: .lockLaterTime, &state, now) == [])
    _ = Self.tap(.time("time", TimeOfDay(1, 10)), on: .lockLaterTime, &state, now)
    #expect(
      Self.tap(.tap("save"), on: .lockLaterTime, &state, now).first
        == .send(.lock(.lockLater(moment(23, 10).addingTimeInterval(2 * 3600)))))
  }

  @Test func aRefusalGoesAwayByItselfAndNeverSitsOnANewerLock() {
    let refused = TonightWords().refusal(.tooEarly).text.plain
    var now = at(22, 30)
    now.facts[.lockRefused] = Fact(.tooEarly, source: .told, asOf: now.now)
    now.now = now.now.addingTimeInterval(61)
    #expect(!home(now).texts.contains(refused))
    var locked = at(23, 30, state: .locked(Locked(since: moment(23, 10))))
    locked.facts[.lockRefused] = Fact(.tooEarly, source: .told, asOf: moment(23, 9))
    locked.now = moment(23, 9).addingTimeInterval(30)
    #expect(!home(locked).texts.contains(refused))
  }

  @Test func skippingIsThePictureAndAsksFirst() {
    let page = sheet(.skipTonight, at(18, 20))
    #expect(page.title?.text == "Skip tonight’s lock?")
    #expect(page.lead?.text.plain == "Your apps stay unlocked until tomorrow at 11:10 pm.")
    // The filled button is the one that keeps the lock.
    #expect(page.main?.label.text == "Keep tonight’s lock")
    #expect(page.others.map(\.label.text) == ["Skip tonight"])
    var state = State()
    let now = at(18, 20)
    #expect(
      Self.tap(.tap("skip-now"), on: .skipTonight, &state, now)
        == [.send(.lock(.skipTonight)), .close])
    #expect(Self.tap(.tap("skip-now"), on: .skipTonight, &state, now) == [.close])
  }

  // MARK: Ending an early lock

  @Test func anEarlyLockCanBeEndedUntilTheUsualTime() {
    let locked = LockState.locked(
      Locked(since: moment(22), early: true, locksAgain: moment(23, 10)))
    let now = at(22, 30, state: locked)
    var state = Home.State()
    #expect(Home.tap(.tap("unlock"), on: .tonight, &state, now) == [.go(.endEarly)])
    let page = sheet(.endEarly, now)
    #expect(page.title?.text == "You locked your apps early.")
    #expect(page.main?.label.text == "Keep them locked")
    guard case .choices(_, let choices, _, _) = page.parts.first else {
      Issue.record("no choices")
      return
    }
    #expect(choices.map(\.name.text.plain) == ["Unlock until 11:10 pm", "It’s urgent"])
    // The lock no longer names a time once it has passed.
    let after = at(23, 30, state: .locked(Locked(since: moment(22), early: true)))
    #expect(
      Home.tap(.tap("unlock"), on: .tonight, &state, after)
        == [.go(.unlockReasons)])
  }

  // MARK: Tonight, and why

  @Test func anOrdinaryNightSaysItsUsual() {
    let page = sheet(.tonightWhy, at(18, 20))
    #expect(page.title?.text == "Tonight")
    #expect(
      page.rowLines == [
        "11:10 pm 6 apps lock", "7:00 am Apps unlock", " Lock later, or skip tonight",
      ])
    #expect(page.main == nil)
  }

  @Test func aChangedNightSaysWhyAndGoesBack() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockLater(moment(23, 40)), at: moment(22, 0))
    let now = snapshot(lock, at(22, 0))
    let page = sheet(.tonightWhy, now)
    #expect(page.rows.first?.detail?.text == "Later tonight, as you chose")
    #expect(page.rowLines.dropLast().last == "Thursday Back to 11:10 pm")
    #expect(page.main?.label.text == "Use my usual times tonight")
  }
}

/// Someone who sets an alarm is told it still rings.
@Test func skippingWithAnAlarmSaysItStillRings() async {
  let lock = StandInLock(People.losesTrack)
  _ = await lock.send(.skipTonight, at: moment(18, 20))
  var now = snapshot(lock, at(18, 20))
  let alarm = PlanLine(.alarm, at: TimeOfDay(7, 0), reason: .theyChose)
  let rings = moment(7)
  now.tonight = Tonight(night: now.night, lines: [.init(alarm, at: rings)])
  // A time in the plan is no alarm until iPhone lists one.
  #expect(home(now).rowLines.isEmpty)
  now.facts[.alarmsHeld] = Fact(.init(rings: [rings]), source: .told, asOf: now.now)
  #expect(home(now).rowLines == ["7:00 am Your alarm still rings"])
  var open = at(18, 20)
  open.tonight = now.tonight
  open.facts[.alarmsHeld] = now.facts[.alarmsHeld]
  let lead = sheet(.skipTonight, open).lead?.text.plain
  #expect(lead?.hasSuffix("Your alarm still rings at 7:00 am.") == true)
}

/// Someone whose plan has the line for tomorrow's tasks sees it, with its time.
@Test func aPlanWithTomorrowsTasksListsThem() {
  let page = home(at(18, 20, People.cantStopThinking))
  #expect(page.rowLines.contains { $0.hasSuffix("Write tomorrow’s tasks") })
}
