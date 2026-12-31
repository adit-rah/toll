import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import LockedPages

@Suite struct LockedFlowTests {
  func page(_ id: PageID, _ now: Snapshot, asked: LockedFlow.Asked? = nil) -> Page {
    LockedFlow.page(id, LockedFlow.State(asked: asked), now)
  }

  func page(_ now: Snapshot) -> Page { page(.unlock, now) }

  func choices(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      if case .choices(_, let some, _, _) = part { some.map(\.id) } else { [] }
    }
  }

  func rows(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      if case .rows(let some) = part { some.map(\.id) } else { [] }
    }
  }

  /// The way to the urgent unlock, as a choice or a button.
  func urgent(_ page: Page) -> PageInput? {
    page.taps(at: .distantPast).first { $0 == .tap("urgent") || $0 == .choose("need", "urgent") }
  }

  @Test func nothingIsWrongOnAnyPage() {
    #expect(Robot(LockedFlow.self).faults == [])
  }

  // MARK: - Someone can always get out

  static let shut: [Snapshot] = [
    night(), night(left: 0), night(left: nil), night(.due), night(.waiting(opens: .distantFuture)),
    night(.overdue(since: .distantPast)), night(.locked(Locked(since: .distantPast, early: true))),
    night(.locked(Locked(since: .distantPast, morning: true))),
    // The lock's file is lost: it knows no times and no apps.
    night(apps: 0, left: nil, noSpan: true), night(apps: 0, left: 0, rules: 0, noSpan: true),
    night(noTimer: true), afternoon(),
  ]

  @Test func urgentOpensEverythingInOneTap() throws {
    for now in Self.shut {
      for id in LockedFlow.pages {
        var state = LockedFlow.start(id, now)
        let tap = try #require(urgent(LockedFlow.page(id, state, now)), "\(id) \(now.lock.state)")
        let steps = LockedFlow.tap(tap, on: id, &state, now)
        #expect(steps == [.send(.lock(.unlock(.urgent))), .go(.unlockedForNow)])
      }
    }
  }

  @Test(arguments: [
    LockState.notSetUp(.access), .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused),
    .broken(.filesUnusable), .open, .skipped, .paused(.ill, until: nil), .away,
  ]) func anAppThatIsShutWhenNothingShouldBeStillOpens(state: LockState) {
    let page = page(night(state))
    #expect(page.title?.text == "Is an app still locked?")
    #expect(urgent(page) == .tap("urgent"))
  }

  /// The page was drawn while apps were locked, and the lock has ended since. The lock answers "not
  /// locked", and whatever they tapped, they're told that apps are open.
  @Test func aTapFromBeforeTheLockEndedSaysThatAppsAreOpen() {
    let open = night(.open)
    for before in Self.shut {
      for input in [
        PageInput.tap("urgent"), .choose("need", "urgent"), .choose("need", "five"),
        .choose("need", "up"),
      ] {
        var state = LockedFlow.start(.unlock, before)
        let steps = LockedFlow.tap(input, on: .unlock, &state, open)
        guard case .go(let next) = steps.last else {
          Issue.record("\(input) leads nowhere")
          continue
        }
        let page = LockedFlow.page(next, state, open)
        #expect(page.title?.text == "Your apps are unlocked.", "\(input)")
        #expect(page.main?.id == "close")
      }
    }
  }

  @Test func helpIsOneTapFromThePageALockedAppOpens() {
    for now in Self.shut {
      var state = LockedFlow.start(.unlock, now)
      #expect(page(now).taps(at: .distantPast).contains(.tap("help")))
      #expect(LockedFlow.tap(.tap("help"), on: .unlock, &state, now) == [.go(PageID("help"))])
    }
  }

  @Test func helpIsALineUnlessAppsAreOpenForAnOrdinary5Minutes() {
    func hasHelp(_ id: PageID, _ now: Snapshot) -> Bool {
      rows(LockedFlow.page(id, LockedFlow.State(), now)) == ["help"]
    }
    let soon = night(after: 240).now
    #expect(hasHelp(.unlockWait, night(.waiting(opens: soon))))
    #expect(hasHelp(.noUnlocksLeft, night(left: 0)))
    #expect(hasHelp(.unlockedForNow, night(.unlocked(.urgent, locksAgain: soon))))
    let noTimer = night(.unlocked(.urgent, locksAgain: soon), noTimer: true)
    #expect(hasHelp(.unlockedForNow, noTimer))
    let five = night(.unlocked(.fiveMinutes, locksAgain: soon))
    #expect(!hasHelp(.unlockedForNow, five))
  }

  // MARK: - What's offered

  @Test func theChoicesSayWhatTheyDoAndHowManyAreLeft() {
    func five(_ now: Snapshot) -> String? {
      for case .choices(_, let some, _, _) in page(now).parts {
        return some.first { $0.id == "five" }?.detail?.text.replacingOccurrences(
          of: "\u{a0}", with: " ")
      }
      return nil
    }
    #expect(five(night(left: 2)) == "Unlocks in 1 minute. 2 of 3 left this week")
    #expect(five(night(left: 0)) == "No 5\u{2011}minute unlocks left this week.")
    #expect(five(night(left: nil)) == "Unlocks in 1 minute")
  }

  @Test func theChoicesAreAlwaysInTheSameOrder() {
    #expect(rows(page(night())) == ["awake", "help"])
    #expect(choices(page(night())) == ["urgent", "five"])
    #expect(choices(page(night(.due))) == ["urgent", "five"])
  }

  @Test func inTheLastHourImUpTakesThePlaceOfFiveMinutes() {
    let now = night(.locked(Locked(since: .distantPast, morning: true)))
    var state = LockedFlow.start(.unlock, now)
    #expect(choices(page(now)) == ["urgent", "up"])
    #expect(
      LockedFlow.tap(.choose("need", "up"), on: .unlock, &state, now)
        == [.send(.lock(.imUp)), .go(.unlockedForNow)])
  }

  @Test func whenTheLocksFileIsLostOnlyWhatOpensForGoodIsOffered() {
    let now = night(apps: 0, left: nil, noSpan: true)
    #expect(choices(page(now)) == ["urgent", "up"])
    for part in page(now).parts {
      guard case .choices(_, let some, _, _) = part else { continue }
      #expect(some[1].detail?.text == "Unlocks now")
    }
  }

  @Test func onlyADaytimeLockSaysNothingAboutSleep() {
    #expect(rows(page(afternoon())) == ["help"])
    #expect(rows(page(night(daytime: 600))) == ["awake", "help"])
  }

  @Test func noneLeftIsSaidWithoutBlameAndUrgentStillWorks() {
    let now = night(left: 0)
    var state = LockedFlow.start(.unlock, now)
    #expect(
      LockedFlow.tap(.choose("need", "five"), on: .unlock, &state, now) == [.go(.noUnlocksLeft)])
    let page = page(.noUnlocksLeft, now)
    #expect(page.title?.text == "No 5\u{2011}minute unlocks left this week.")
    #expect(page.lead?.text == "You get 3 more on Monday at noon.")
    #expect(choices(page) == ["urgent"])
    #expect(self.page(.noUnlocksLeft, night(left: 0, rules: 0)).lead == nil)
    #expect(self.page(.noUnlocksLeft, night(left: 0, rules: nil)).lead == nil)
    // Monday came while the page was open.
    #expect(choices(self.page(.noUnlocksLeft, night(left: 3))) == ["urgent", "five"])
  }

  // MARK: - 5 minutes

  @Test func fiveMinutesWaitsAMinuteAndCanBeCalledOff() {
    var state = LockedFlow.start(.unlock, night())
    #expect(
      LockedFlow.tap(.choose("need", "five"), on: .unlock, &state, night())
        == [.send(.lock(.unlock(.fiveMinutes))), .go(.unlockWait)])
    let waiting = night(.waiting(opens: night(after: 60).now), after: 22)
    let page = LockedFlow.page(.unlockWait, state, waiting)
    #expect(page.title?.text == "Your apps unlock in 38\u{a0}seconds.")
    #expect(page.lead?.text == "Then you have 5 minutes.")
    #expect(page.everySecond)
    // The same row as on the page before, over the button that calls it off.
    #expect(choices(page) == ["urgent"])
    #expect(page.main?.id == "keep" && rows(page) == ["help"])
    #expect(
      LockedFlow.tap(.tap("keep"), on: .unlockWait, &state, waiting)
        == [.send(.lock(.keepLocked)), .close])
  }

  @Test func theLastSecondIsOneSecond() {
    let now = night(.waiting(opens: night().now), after: 3)
    #expect(page(.unlockWait, now).title?.text == "Your apps unlock in 1\u{a0}second.")
  }

  @Test func theEndOfAnEarlyLockIsntCalledFiveMinutes() {
    let now = night(.waiting(opens: night(after: 60).now), tonight: .byHand)
    #expect(page(now).lead == nil)
    let asked = LockedFlow.Asked(kind: .fiveMinutes, at: now.now)
    #expect(page(.unlockWait, now, asked: asked).lead != nil)
  }

  @Test func whenIPhoneRefusesTheTimerOnlyWhatStillWorksIsOffered() {
    let asked = LockedFlow.Asked(kind: .fiveMinutes, at: night().now)
    let page = page(.unlockWait, night(after: 2), asked: asked)
    #expect(page.title?.text == "Your apps are still locked.")
    #expect(choices(page) == ["urgent"])
  }

  @Test func afterFiveMinutesItSaysSoAndOffersThemAgain() {
    let asked = LockedFlow.Asked(kind: .fiveMinutes, at: night().now)
    let page = page(.unlockWait, night(after: 361), asked: asked)
    #expect(page.title?.text == "Your 5 minutes are up.")
    #expect(choices(page) == ["urgent", "five"])
  }

  @Test func beforeALockIsRecordedNothingSaysAppsAreLocked() {
    let due = night(.due)
    var state = LockedFlow.start(.unlock, due)
    _ = LockedFlow.tap(.choose("need", "five"), on: .unlock, &state, due)
    let page = LockedFlow.page(.unlockWait, state, due)
    #expect(page.title?.text == "A 5\u{2011}minute unlock can’t start now.")
    #expect(page.lead?.text == "“It’s urgent” still works.")
    #expect(choices(page) == ["urgent"])
    for page in [page, self.page(due), self.page(.noUnlocksLeft, night(.due, left: 0))] {
      #expect(page.main?.id == "close")
    }
  }

  // MARK: - Unlocked

  func open(_ minutes: Double, noTimer: Bool = false, apps: Int = 6) -> Snapshot {
    night(
      .unlocked(.urgent, locksAgain: night(after: minutes * 60).now), apps: apps,
      noTimer: noTimer)
  }

  @Test func itSaysHowLongAndThatTheyLockAgain() {
    let page = page(.unlockedForNow, open(5))
    #expect(page.title?.text == "Your apps are unlocked for 5\u{a0}minutes.")
    #expect(page.lead?.text == "Then they lock again.")
    #expect(page.taps(at: .distantPast) == [.tap("close"), .tap("lock"), .tap("help")])
    #expect(self.page(open(0.2)).title?.text == "Your apps are unlocked for 1\u{a0}minute.")
  }

  @Test func anHourIsCalledAnHour() {
    #expect(page(open(60)).title?.text == "Your apps are unlocked for 1\u{a0}hour.")
    #expect(page(open(59)).title?.text == "Your apps are unlocked for 59\u{a0}minutes.")
  }

  /// The page is the same as after "It's urgent", but for the time that's left, and once apps are
  /// locked again it's the page anyone gets.
  @Test func nothingSaysThatSomeoneReachedForHelp() {
    #expect(page(open(60)).lead == page(open(5)).lead)
    #expect(page(open(60)).taps(at: .distantPast) == page(open(5)).taps(at: .distantPast))
    let now = night()
    for kind in [UnlockKind.urgent, .fiveMinutes] {
      var state = LockedFlow.State(asked: .init(kind: kind, at: now.now))
      _ = LockedFlow.tap(.tap("help"), on: .unlock, &state, now)
      let later = night(after: 3700)
      #expect(LockedFlow.page(.unlock, state, later) == page(later))
    }
  }

  @Test func withNoTimerItPromisesNoTime() {
    let page = page(.unlockedForNow, open(5, noTimer: true))
    #expect(page.title?.text == "Your apps are unlocked.")
    #expect(page.lead?.text == "They may not lock again by themselves.")
    #expect(page.taps(at: .distantPast).contains(.tap("lock")))
    #expect(
      !self.page(open(5, noTimer: true, apps: 0)).taps(at: .distantPast).contains(.tap("lock")))
  }

  @Test func rightBeforeTheMorningItDoesntSayTheyLockAgain() {
    let page = page(.unlockedForNow, open(346))
    #expect(page.lead == nil)
    #expect(!page.taps(at: .distantPast).contains(.tap("lock")))
  }

  @Test func aLockLeftOnByMistakeOpensWithTheMainButton() {
    #expect(page(night(.overdue(since: .distantPast))).main?.id == "urgent")
  }
}
