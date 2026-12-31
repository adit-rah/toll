import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import HomePages

/// Every state the lock can be in has a home that says what's going on and the one thing to do.
@Suite struct StateTests {
  static let soon = moment(21, 30)
  static let states: [LockState] = [
    .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times), .broken(.accessOff),
    .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable), .open, .skipped,
    .paused(.chosen, until: nil), .paused(.ill, until: soon), .away, .due,
    .locked(Locked(since: moment(18))), .overdue(since: moment(7)), .waiting(opens: soon),
    .unlocked(.fiveMinutes, locksAgain: soon), .unlocked(.urgent, locksAgain: soon),
  ]

  @Test(arguments: states, People.all)
  func homeSaysSomethingAndNeverLockedUnlessItIs(state: LockState, person: Person) {
    let now = at(20, 0, person, state: state)
    let page = home(now)
    #expect(page.headline != nil)
    let words =
      [page.headline?.above, page.headline?.value, page.headline?.below]
      .compactMap { $0 } + page.texts
    let claimsLocked = words.contains { $0.hasPrefix("Apps locked until") }
    #expect(claimsLocked == now.lock.isLocked)
  }

  @Test func thePicturesEvening() {
    let page = home(at(18, 20))
    #expect(page.said == "Apps lock at 11:10 pm")
    #expect(page.headline?.below == "4 h 50 min left")
    #expect(
      page.rowLines == [
        "9:30 pm Free time", "10:40 pm Dim the lights",
        "11:00 pm \(SharedWords(name: .current).reminder.text)",
      ])
    #expect(page.buttons == ["Lock now", "Lock later"])
    #expect(page.main == nil)
    guard case .pair(let first, _)? = page.parts.last else {
      Issue.record("not side by side")
      return
    }
    #expect(first.label.spoken?.plain == "Lock now. Apps unlock at 7:00 am.")
  }

  @Test func theButtonIsOfferedFromSixHoursBefore() {
    #expect(home(at(17, 9)).buttons == [])
    #expect(home(at(17, 10)).buttons == ["Lock now", "Lock later"])
    #expect(home(at(8, 0)).buttons == [])
  }

  @Test(arguments: [
    (LockState.broken(.accessOff), "iPhone turned off access", "Turn access back on"),
    (.broken(.appsGone), "Your chosen apps are gone", "Choose apps"),
    (.broken(.timersRefused), "iPhone didn’t take the lock times", "Try again"),
    (.broken(.filesUnusable), "Your lock settings can’t be read", "Choose apps"),
    (.notSetUp(.access), "Screen Time access is off", "Turn on access"),
    (.notSetUp(.apps), "You haven’t chosen any apps", "Choose apps"),
    (.notSetUp(.times), "No lock times yet", "Set the times"),
  ])
  func eachProblemTakesTheBigTimeAndHasOneFix(state: LockState, above: String, fix: String) {
    let page = home(at(20, 0, state: state))
    #expect(page.headline?.above == above)
    #expect(page.buttons == [fix])
    // Nothing that won't happen is listed as coming.
    #expect(!page.rowLines.contains { $0.hasSuffix("lock") || $0.hasSuffix("Dim the lights") })
  }

  @Test func accessOffIsThePicture() {
    let page = home(at(18, 20, state: .broken(.accessOff)))
    #expect(page.said == "iPhone turned off access Locking is off")
    #expect(page.headline?.below == "6 apps won’t lock tonight.")
    #expect(page.rowLines == ["9:30 pm Free time"])
  }

  @Test func afterANoIPhoneOnlyAsksInSettings() {
    var now = at(20, 0, state: .broken(.accessOff))
    var state = Home.State()
    #expect(Home.tap(.tap("access"), on: .tonight, &state, now) == [.ask(.screenTime)])
    now.allowed[.screenTime] = false
    #expect(Home.tap(.tap("access"), on: .tonight, &state, now) == [.ask(.systemSettings)])
  }

  @Test func lockedHasTwoThingsToDoAndUndoWhileItWorks() {
    let undo = moment(23, 10).addingTimeInterval(10)
    let locked = Locked(since: moment(23, 10), early: false, undoUntil: undo)
    var now = at(23, 10, state: .locked(locked))
    let page = home(now)
    #expect(page.said == "Apps locked until 7:00 am")
    #expect(page.headline?.below == "Phone calls and your other apps still work.")
    #expect(page.rows.map(\.id) == ["sleep-help", "unlock"])
    #expect(
      page.rows.map { $0.detail?.text } == ["See what can help", "Right away if it’s urgent"])
    #expect(page.parts.contains(.undo(id: "undo", Phrase("Undo"), until: undo)))
    now.now = undo
    #expect(!home(now).parts.contains(.undo(id: "undo", Phrase("Undo"), until: undo)))
  }

  @Test func theLastHourAlsoOffersImUp() {
    let now = at(6, 30, state: .locked(Locked(since: moment(23, 10), morning: true)))
    let page = home(now)
    #expect(page.rows.map(\.id) == ["sleep-help", "unlock"])
    #expect(page.rows.allSatisfy { $0.detail == nil })
    #expect(page.choiceIDs == ["im-up"])
    #expect(
      page.parts.contains(
        .choices(
          id: "night",
          [Choice("im-up", Phrase("I’m up"), detail: Phrase("Unlocks your apps until tonight"))],
          chosen: [], many: false)))
  }

  @Test func whatWasSavedInTheNightIsSaidToStartLater() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(
      .setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(6)))), at: moment(1))
    #expect(home(snapshot(lock, at(1, 0))).texts.contains("New times start tomorrow."))
  }

  @Test func waitingAndUnlockedCountInsteadOfGivingATime() {
    let waiting = home(at(1, 14, state: .waiting(opens: moment(1, 15))))
    #expect(waiting.said == "Apps locked until 7:00 am")
    #expect(waiting.main?.label.text == "Keep them locked")
    #expect(waiting.texts == ["Your apps unlock in"])
    let open = home(at(1, 14, state: .unlocked(.urgent, locksAgain: moment(1, 19))))
    #expect(open.main?.label.text == "Lock them again now")
  }

  @Test func withNoTimerToLockNothingPromisesATime() {
    var now = at(1, 14, state: .unlocked(.urgent, locksAgain: moment(1, 19)))
    now.lock = LockStatus(
      now.lock.state, span: now.lock.span, apps: 6, unlocksLeft: 3, version: 0,
      hasNoTimerToLock: true)
    let page = home(now)
    #expect(page.headline?.below?.hasPrefix("Open ") == true)
    #expect(!page.parts.contains { if case .countdown = $0 { true } else { false } })
  }

  @Test func overdueSaysItsUnlockedAndWhatToDoNextTime() {
    let page = home(at(7, 24, state: .overdue(since: moment(7))))
    #expect(page.headline?.above == "Your apps are unlocked")
    #expect(page.headline?.value == "7:24 am")
    #expect(page.headline?.below == "They should have unlocked at 7:00 am.")
    #expect(page.texts.first == "What to do next time")
    #expect(page.rows.map(\.name.text) == ["Tell us about it"])
  }

  @Test func dueNeverClaimsALock() {
    let page = home(at(23, 30, state: .due))
    #expect(page.said == "Apps lock at 11:10 pm")
    #expect(page.headline?.below == "Not locked yet.")
    #expect(page.buttons == ["Lock now"])
    #expect(page.rows.isEmpty)
  }

  @Test func skippedIsThePicture() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.skipTonight, at: moment(18, 20))
    var now = snapshot(lock, at(18, 20))
    let page = home(now)
    #expect(page.said == "Next lock, tomorrow 11:10 pm")
    #expect(page.headline?.below == "Your apps stay unlocked tonight.")
    #expect(page.main?.label.text.plain == "Lock at 11:10 pm after all")
    // Past the usual time, the same button locks at once and says so.
    now = snapshot(lock, at(23, 30))
    #expect(home(now).main?.label.text == "Lock apps now")
    var state = Home.State()
    #expect(
      Home.tap(.tap("after-all"), on: .tonight, &state, now)
        == [.send(.lock(.useUsualTonight))])
    #expect(Home.tap(.tap("after-all"), on: .tonight, &state, now) == [])
    #expect(Home.page(.tonight, state, now).main?.enabled == false)
  }

  @Test func pausedSaysUntilWhenAndTurningOnAtNightSaysItLocks() {
    let saturday = at(18, 20).now.addingTimeInterval(3 * 86_400)
    let page = home(at(18, 20, state: .paused(.away, until: saturday)))
    #expect(page.headline?.value == "Saturday")
    #expect(page.main?.label.text.plain == "Turn \(TonightWords().name.description) back on")
    let night = home(at(1, 0, state: .paused(.chosen, until: nil)))
    #expect(night.main?.label.text == "Turn on and lock now")
  }

  @Test func aQuestionIsOneLineUnderTheListAndNeverAtNight() {
    var now = at(18, 20)
    let question = Message(
      id: "later", rank: .question, title: Phrase("Move your lock to 11:30 pm?"),
      shows: DateInterval(start: now.now, duration: 60), opens: PageID("offer"))
    now.facts[.homeQuestion] = Fact(question, source: .told, asOf: now.now)
    let line = Row("question", question.title)
    #expect(home(now).rows.last == line && home(now).rows.count > 1)
    // One list, with the times over it.
    #expect(home(now).parts.filter { if case .rows = $0 { true } else { false } }.count == 1)
    #expect(home(now).buttons == ["Lock now", "Lock later"])
    var state = Home.State()
    #expect(Home.tap(.tap("question"), on: .tonight, &state, now) == [.go(PageID("offer"))])
    var night = at(1, 0, state: .due)
    night.facts = now.facts
    #expect(!home(night).rows.contains(line))
  }

  @Test func theCoffeeLineSaysWhyAndOpeningItPutsItAway() {
    var now = at(9, 0)
    let ok = AppCommand.answer(message: "coffee-card", .yes)
    let card = Message(
      id: "coffee-card", rank: .plan, title: Phrase("Last coffee by 2:50 pm"),
      detail: Phrase("You usually leave at 8:20 am, so it’s here before you go."),
      buttons: [
        .init(Phrase("OK"), ok), .init(Phrase("Why 2:50 pm?"), .open(PageID("why-lastCoffee"))),
      ],
      shows: DateInterval(start: now.now, duration: 60), opens: PageID("why-lastCoffee"))
    now.facts[.homeQuestion] = Fact(card, source: .told, asOf: now.now)
    let page = home(now)
    #expect(page.parts.last == .rows([Row("question", card.title, detail: card.detail)]))
    // The list doesn't say it a second time.
    #expect(!page.rows.contains { $0.id == "lastCoffee" })
    var state = Home.State()
    #expect(
      Home.tap(.tap("question"), on: .tonight, &state, now)
        == [.send(ok), .go(PageID("why-lastCoffee"))])
  }

  @Test func aSnagHasOneLineThatOpensItsPageAndNeverAtNight() {
    var now = at(18, 20)
    now.snagToTell = .lost
    let line = Row("snag", SharedWords(name: .current).hitASnag)
    #expect(home(now).rows.filter { $0 == line }.count == 1)
    var state = Home.State()
    #expect(Home.tap(.tap("snag"), on: .tonight, &state, now) == [.go(PageID("snag"))])
    var night = at(1, 0, state: .due)
    night.snagToTell = .lost
    #expect(!home(night).rows.contains(line))
    #expect(!home(at(18, 20)).rows.contains(line))
  }

  @Test func someoneWithJustTheLockOrNoSleepDataIsMissingNothing() {
    for person in [People.shiftWorker, People.insomnia, People.typedTimes] {
      let page = home(at(20, 0, person))
      #expect(page.said?.hasPrefix("Apps lock at") == true)
      #expect(page.rowLines.contains { $0.hasSuffix("Apps lock") })
    }
  }

  /// By day a daytime lock is no reason to black the screen.
  @Test func aDaytimeLockByItselfNeverFades() {
    var now = Snapshot.standIn(at: .init(14), state: .locked(Locked(since: .distantPast)))
    let study = DaytimeOn(id: UUID(), name: "Study", until: now.now.addingTimeInterval(3 * 3600))
    now.lock = LockStatus(
      now.lock.state, span: nil, apps: 3, unlocksLeft: 3, version: now.lock.version,
      daytime: [study])
    var state = Home.State()
    #expect(Home.tap(.leftAlone, on: .tonight, &state, now) == [])
  }
}

/// Paused to a day: the alarm, the day it all starts again, and the way back by name.
@Test func pausedToADayListsTheAlarmAndTheDayItStartsAgain() {
  let saturday = at(18, 20).now.addingTimeInterval(3 * 86_400)
  var now = at(18, 20, state: .paused(.away, until: saturday))
  let alarm = PlanLine(.alarm, at: TimeOfDay(7, 0), reason: .theyChose)
  let rings = moment(7)
  now.tonight = Tonight(night: now.night, lines: [.init(alarm, at: rings)])
  now.facts[.alarmsHeld] = Fact(.init(rings: [rings]), source: .told, asOf: now.now)
  let page = home(now)
  let name = TonightWords().name.description
  #expect(page.headline?.below == "Your apps won’t lock tonight.")
  #expect(page.rowLines == ["7:00 am Your alarm still rings", "Saturday \(name) starts again"])
  #expect(page.rows.last?.end == .nothing(nil))
  #expect(page.main?.label.text.plain == "Turn \(name) back on")
}
