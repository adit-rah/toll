import Pages
import Promises
import StandIns
import Testing

@testable import SetupPages

/// What setup says where something is decided.
@Suite struct SetupSaysTests {
  private let state = Setup.State(kept: SetupKept(), hasTrouble: false)

  private func now(_ allowed: [SystemQuestion: Bool] = [:]) -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    now.allowed = allowed
    return now
  }

  private func said(_ page: Page) -> [String] {
    page.parts.compactMap {
      switch $0 {
      case .note(let words), .factLine(let words), .words(let words), .done(let words):
        words.text.replacing("\u{a0}", with: " ")
      default: nil
      }
    }
  }

  @Test func whatIPhoneAsksFirstIsSaidByTheButtonUntilItHasAsked() {
    let asks = "iPhone asks for Screen Time access first."
    func none(_ allowed: [SystemQuestion: Bool]) -> Snapshot {
      var now = now(allowed)
      now.lock = LockStatus(.open, span: now.lock.span, apps: 0, unlocksLeft: 3, version: 1)
      return now
    }
    let before = Setup.page(.whichApps, state, none([:]))
    #expect(said(before).last == asks && before.lead?.text.hasPrefix("You can still") == true)
    let after = Setup.page(.whichApps, state, none([.screenTime: true]))
    #expect(said(after).last == "Screen Time is on" && !said(after).contains(asks))
  }

  @Test func aWeekendStartsOneHourLaterAndSaysBothTimes() {
    let week = SleepTimes(asleep: TimeOfDay(23, 30), awake: TimeOfDay(7))
    #expect(Setup.weekend(after: week).awake == TimeOfDay(8))
  }

  @Test func howToAddTheWidgetIsOnePage() {
    let one = Setup.page(.widgetSteps, state, now())
    #expect(one.main?.label.text == "Done")
  }

  @Test func sleepTimesOpenedLaterDontSayAppleHealthCameUpEmpty() {
    var later = now([.health: true])
    var kept = SetupKept()
    kept.finished = true
    later.own[.setup] = kept
    let page = Setup.page(.typeTimes, Setup.start(.typeTimes, later), later)
    #expect(page.lead == nil && page.others.isEmpty)
  }

  /// 11:30 is nobody’s time until they say so.
  @Test func timesNobodySaidAreCalledExamples() {
    let byHand = Setup.page(.typeTimes, state, Snapshot.brandNew())
    #expect(byHand.lead?.text == "These times are examples. Change them to yours.")
    let after = Setup.page(.typeTimes, state, Snapshot.brandNew([.health: true]))
    #expect(
      after.lead?.text == "Apple Health couldn’t fill this in. Change these examples to your times."
    )
    var lockOnly = state
    lockOnly.kept.justTheLock = true
    let locks = Setup.page(.lockTimes, lockOnly, Snapshot.brandNew())
    #expect(locks.lead == byHand.lead)
    var theirs = state
    theirs.kept.week = SleepTimes(asleep: TimeOfDay(0), awake: TimeOfDay(8))
    #expect(Setup.page(.typeTimes, theirs, Snapshot.brandNew()).lead == nil)
  }

  @Test func timesAfterAppleHealthSayWhyTheyAreAsked() {
    let page = Setup.nothingFound(.foundTimes, step: 2, state, now([.health: true]))
    #expect(page.lead?.text == "Apple Health couldn’t fill this in. A rough time is fine.")
  }
}

/// Setup's count belongs to setup: the same pages opened later have none.
@Suite struct NoCountOutsideSetupTests {
  static let shared: [PageID] = [
    .widgetOffer, .typeTimes, .lockTimes, .intoBed, .foundTimes, .justTheLock, .keepsUp, .whichApps,
    .weekendTimes, .lockDays, .widgetSteps, .daySleep, .howOften,
  ]

  @Test(arguments: shared)
  func openedFromElsewhereItHasNoCount(_ page: PageID) {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    var kept = SetupKept()
    kept.finished = true
    now.own[.setup] = kept
    #expect(Setup.page(page, Setup.start(page, now), now).step == nil)
  }
}

extension Snapshot {
  /// Nothing known and nothing set up.
  static func brandNew(_ allowed: [SystemQuestion: Bool] = [:]) -> Snapshot {
    var now = Snapshot.standIn(at: TimeOfDay(19), state: .notSetUp(.access))
    (now.plan, now.usual, now.allowed) = (nil, nil, allowed)
    now.facts = Facts()
    return now
  }
}
