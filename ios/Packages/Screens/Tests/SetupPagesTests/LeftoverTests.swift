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
      if case .note(let words) = $0 { words.text.replacing("\u{a0}", with: " ") } else { nil }
    }
  }

  @Test func screenTimeSaysWhatItIsForAndThenThatItIsOn() {
    let before = Setup.page(.whichApps, state, now())
    #expect(
      said(before).first?.hasSuffix(" needs Screen Time to lock apps. iPhone asks next.") == true)
    let after = Setup.page(.whichApps, state, now([.screenTime: true]))
    #expect(said(after) == ["✓ Screen Time is on"])
  }

  @Test func aWeekendStartsOneHourLaterAndSaysBothTimes() {
    let week = SleepTimes(asleep: TimeOfDay(23, 30), awake: TimeOfDay(7))
    #expect(Setup.weekend(after: week).awake == TimeOfDay(8))
  }

  @Test func theWidgetIsOnePage() {
    #expect(!Setup.pages.contains(PageID("setup-widget")))
    let one = Setup.page(.widgetSteps, state, now())
    #expect(one.main?.label.text == "Done")
  }

  @Test func sleepTimesOpenedLaterDontSayAppleHealthCameUpEmpty() {
    var later = now([.health: true])
    var kept = SetupKept()
    kept.finished = true
    later.own[.setup] = kept
    let page = Setup.page(.typeTimes, Setup.start(.typeTimes, later), later)
    #expect(page.lead?.text == "A rough time is fine. You can change it later.")
  }

  @Test func timesAfterAppleHealthSayWhyTheyAreAsked() {
    let page = Setup.nothingFound(.foundTimes, step: 4, state, now([.health: true]))
    #expect(page.lead?.text == "Apple Health couldn’t fill this in. A rough time is fine.")
  }
}

/// Setup's count belongs to setup: the same pages opened later have none.
@Suite struct NoCountOutsideSetupTests {
  static let shared: [PageID] = [
    .sleepTimes, .typeTimes, .lockTimes, .intoBed, .foundTimes, .justTheLock, .keepsUp, .whichApps,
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
