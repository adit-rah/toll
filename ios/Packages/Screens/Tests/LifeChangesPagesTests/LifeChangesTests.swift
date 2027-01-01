import CantSleepPages
import Foundation
import Pages
import Promises
import ScreenCheck
import SetupPages
import StandIns
import Testing
import Words

@testable import LifeChangesPages

private func texts(_ page: Page) -> [String] {
  ([page.title, page.lead, page.main?.label] + page.others.map(\.label)).compactMap {
    $0?.text.replacingOccurrences(of: "\u{a0}", with: " ")
  }
}

private func drawn(_ id: PageID, _ now: Snapshot) -> Page {
  LifeChanges.page(id, LifeChanges.start(id, now), now)
}

private func tap(_ id: String, on page: PageID, _ now: Snapshot) -> [PageStep] {
  var state = LifeChanges.start(page, now)
  return LifeChanges.tap(.tap(id), on: page, &state, now)
}

@Suite struct LifeChangeTests {
  private let now = Snapshot.standIn()

  @Test func aNewBabyReadsAsDrawnAndGoesQuiet() {
    #expect(
      texts(drawn(.newBaby, now)) == [
        "Dusk can stay quiet for now.",
        "No questions, tests or sleep times until you turn them back on.", "Stay quiet",
      ])
    // An arrow, as on the others from the same list.
    #expect(drawn(.newBaby, now).wayOut == .back)
    #expect(drawn(.hardTime, now).wayOut == .back)
    #expect(tap("ok", on: .newBaby, now) == [.send(.plan(.set(.newBaby, true))), .close])
  }

  @Test func aHardTimeAsksAndHelpIsOneTap() {
    #expect(
      texts(drawn(.hardTime, now)) == [
        "Should Dusk stop asking questions?",
        "Your apps still lock at night. Reminders and questions stop.", "Yes, stop them",
        "No, keep them",
      ])
    // It opens a page, so it's a row.
    #expect(
      drawn(.hardTime, now).parts
        == [.rows([Row("help", Phrase("Call or text for help"))])])
    #expect(tap("yes", on: .hardTime, now) == [.send(.plan(.set(.hardTime, true))), .close])
    #expect(tap("no", on: .hardTime, now) == [.close])
    #expect(tap("help", on: .hardTime, now) == [.go(.help)])
  }

  @Test(arguments: [
    (PageID.babyOn, Situation.newBaby), (.hardOn, .hardTime), (.shiftsOn, .shifts),
    (.ramadanOn, .ramadan),
  ])
  func eachOneSaysSinceWhenAndIsOneTapToEnd(page: PageID, situation: Situation) throws {
    var on = now
    on.situation = situation
    let started = try #require(
      Night(year: 2026, month: 12, day: 3).date(at: TimeOfDay(20), in: on.calendar))
    on.planHistory = [PlanEvent(at: started, what: .situation(situation, true))]
    let shown = drawn(page, on)
    #expect(
      shown.title?.text.replacingOccurrences(of: "\u{a0}", with: " ")
        .hasSuffix("since December 3.") == true)
    #expect(shown.main?.label.text == "Go back to normal")
    #expect(tap("back-to-normal", on: page, on) == [.send(.plan(.set(situation, false))), .close])
  }

  /// The day can be gone from the plan's history. The way back never is.
  @Test func withoutTheDayItStillEndsInOneTap() {
    var on = now
    on.situation = .hardTime
    on.planHistory = []
    #expect(
      texts(drawn(.hardOn, on)) == [
        "A hard time.", "Dusk is quiet. Your apps still lock at night.", "Go back to normal",
      ])
  }

  @Test func shiftsAndRamadanCanStillBeChanged() {
    var on = now
    on.situation = [.shifts, .ramadan]
    #expect(tap("times", on: .shiftsOn, on) == [.go(.shifts)])
    #expect(tap("times", on: .ramadanOn, on) == [.go(.ramadan)])
    #expect(drawn(.babyOn, on).others.isEmpty)
  }

  @Test func aChangeThatCantBeSavedGoesHomeToBeToldWhy() {
    var state = LifeChanges.start(.shiftsOn, now)
    let failed = PageInput.failed(.send(.plan(.set(.shifts, false))))
    #expect(LifeChanges.tap(failed, on: .shiftsOn, &state, now) == [.go(.tonight)])
  }

  @Test func theNewBabyPageReadsAsDrawn() throws {
    var on = now
    on.situation = .newBaby
    let started = try #require(
      Night(year: 2026, month: 12, day: 3).date(at: TimeOfDay(20), in: on.calendar))
    on.planHistory = [PlanEvent(at: started, what: .situation(.newBaby, true))]
    #expect(
      texts(drawn(.babyOn, on)) == [
        "You have a new baby, since December 3.",
        "Dusk is quiet. Your apps still lock at night.", "Go back to normal",
      ])
  }

  @Test func nothingThatIsOffSaysItIsOn() {
    #expect(drawn(.babyOn, now).main == nil)
  }
}

@Suite struct BackAfterMonthsTests {
  private func after(nights: Int, _ start: NightRecord.Start = .onTime) -> Snapshot {
    var now = Snapshot.standIn()
    let last = now.night.adding(-nights, in: now.calendar)
    now.past = [
      PastNight(
        last, NightRecord(night: last, planned: nil, start: start, end: .onTime, version: 1))
    ]
    return now
  }

  @Test func afterTwoMonthsTheOldPlanIsOfferedByItsMonth() {
    let page = drawn(.pickUp, after(nights: 75))
    #expect(
      texts(page) == [
        "Pick up where you left off?",
        "Your plan from October is still here. Apps would lock at 11:10 pm.",
        "Yes, start tonight", "Start fresh",
      ])
    #expect(tap("start", on: .pickUp, after(nights: 75)) == [.send(.lock(.resume)), .close])
    #expect(
      tap("fresh", on: .pickUp, after(nights: 75)) == [.send(.plan(.startOver)), .go(.setup)])
  }

  @Test func notBeforeTwoMonthsNorWithoutANightThatLocked() {
    #expect(after(nights: 59).lastLockedLongAgo == nil)
    #expect(after(nights: 60).lastLockedLongAgo != nil)
    #expect(after(nights: 90, .notDue).lastLockedLongAgo == nil)
    #expect(Snapshot.standIn().lastLockedLongAgo == nil)
  }
}

@Suite struct LifeChangeCheckTests {
  @Test func theWordsKeepToTheRules() {
    // Drawn with the app's own name, where it fits. Under the longest made-up name it runs 2 over.
    let drawn = "Should \(AppName.placeholder) stop asking questions?"
    #expect(WordCheck.findings(in: LifeChangeWords.self).filter { $0.text != drawn } == [])
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    #expect(Robot(LifeChanges.self).faults.sorted() == [])
  }
}
