import Foundation
import Pages
import Promises
import Testing
import Trials
import Words

@testable import SundayPages

@Suite struct SundayPageTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: SundayWords.self) == [])
  }

  @Test func theFirstSundayAsksOnlyWhetherTheTimeIsRight() async {
    let phone = await Phone()
    phone.wrote(0..<6)
    phone.at(6, 12)
    phone.at(13, 12)
    let page = phone.drawn
    #expect(page.everything.contains("Your apps locked on 6 of 6 nights."))
    #expect(page.choiceIDs == ["early", "right", "late"])
    await phone.put(.choose("lock", "right"))
    #expect(phone.page == .sundayDone)
    #expect(phone.drawn.everything.contains { $0.hasPrefix("Apps lock at ") })
  }

  @Test func aBadWeekIsNotCounted() async {
    let phone = await Phone()
    phone.wrote(0..<7, .never)
    await phone.reviewed(-1)
    #expect(!phone.drawn.everything.contains { $0.contains(" of 7 ") && $0.hasPrefix("Your apps") })
  }

  @Test func aNightNobodyWroteDownIsLeftOutOfTheCount() async {
    let phone = await Phone()
    phone.wrote(0..<6)
    await phone.reviewed(-1)
    let said = "Your apps locked on 6 of 6 nights. Dusk didn’t change anything this week."
    #expect(phone.drawn.everything.contains(said))
  }

  @Test func tooFewNightsSayWhenTheFirstWeekShows() async {
    let phone = await Phone()
    phone.wrote(0..<3)
    #expect(phone.drawn.everything.contains("Your first week shows here on Sunday."))
  }

  @Test func someoneCanSayThatsEnoughEarlierNights() async {
    let phone = await secondSunday()
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "no"))
    var state = Sunday.State()
    let steps = Sunday.tap(.choose("change", "enough"), on: phone.page, &state, phone.snapshot)
    #expect(steps.contains(.send(.plan(.told(question: "enough", answers: ["yes"])))))
  }

  @Test func keepingThePlanIsSaidBack() async {
    let phone = await secondSunday()
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "no"))
    await phone.put(.choose("change", "keep"))
    #expect(phone.drawn.everything.contains("Your plan stays the same."))
  }

  private func secondSunday() async -> Phone {
    let phone = await Phone()
    phone.wrote(0..<14)
    await phone.reviewed(7)
    phone.at(14, 12)
    return phone
  }

  /// Shape tells weekends apart, so there is no key, and what the week did is read in one go.
  @Test func theWeekIsOneChartWithNoKeyAndOneParagraph() async {
    let phone = await secondSunday()
    var now = phone.snapshot
    let wakes = (7..<14).map { WakeUp(phone.night($0), TimeOfDay(7)) }
    now.facts[.recentWakeUps] = Fact(wakes, source: .measured(nights: 7), asOf: now.now)
    let page = Sunday.page(.sunday, Sunday.State(), now)
    var charts: [Chart] = []
    var said: [String] = []
    for part in page.parts {
      if case .chart(let chart) = part { charts.append(chart) }
      if case .words(let words) = part { said.append(words.text) }
    }
    #expect(charts.map(\.series.isEmpty) == [true])
    #expect(said.count == 1)
    #expect(said.first?.contains("nights. ") == true)
  }

  @Test func theChangeIsAskedAfterLyingAwakeAndYesMovesTheLock() async {
    let phone = await secondSunday()
    let before = phone.lock.usual()?.byWeekday[1]?.lock
    await phone.put(.tap("next"))
    #expect(phone.page == .sundayAwake)
    #expect(
      phone.drawn.everything.contains(
        "Are you awake longer at night, or worrying more about sleep?"))
    await phone.put(.choose("awake", "no"))
    #expect(phone.drawn.everything.contains("Lock apps 15 minutes earlier?"))
    await phone.put(.choose("change", "yes"))
    #expect(phone.lock.usual()?.byWeekday[1]?.lock == before?.adding(-15))
    #expect(phone.page == .sundayDone)
  }

  @Test func oneYesSaysWhyNothingEarlierIsSuggested() async {
    let phone = await secondSunday()
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "yes"))
    #expect(
      phone.drawn.everything.contains("Dusk won’t suggest an earlier night this week."))
  }

  @Test func theSecondYesOffersJustTheLockOnce() async {
    let phone = await secondSunday()
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "yes"))
    phone.page = .sunday
    phone.wrote(14..<21)
    phone.at(21, 12)
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "yes"))
    #expect(phone.drawn.everything.contains("Just the lock"))
    await phone.put(.tap("plan"))
    #expect(phone.drawn.everything.contains("Dusk won’t suggest an earlier night again."))
    #expect(!phone.snapshot.situation.contains(.justTheLock))
  }

  @Test func somethingThatIsNotWorkingChangesThePlan() async {
    let phone = await secondSunday()
    let before = phone.lock.usual()?.byWeekday[1]?.lock
    phone.page = .notWorking
    await phone.put(.choose("what", "cant"))
    #expect(phone.lock.usual()?.byWeekday[1]?.lock == before?.adding(15))
    phone.page = .notWorking
    await phone.put(.choose("what", "awake"))
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
  }

  /// It stands under the window, as the other questions about the plan do.
  @Test func soonerIsAskedUnderTheWindow() async {
    let phone = await secondSunday()
    var now = phone.snapshot
    now.facts[.planAsks] = Fact([.sooner], source: .told, asOf: now.now)
    now.facts[.lockMoved] = Fact(LockMoved(minutes: 30, weeks: 2), source: .told, asOf: now.now)
    let page = Sunday.page(.askSooner, Sunday.State(), now)
    #expect(page.title?.text.hasPrefix("Do you fall asleep sooner") == true)
    #expect(page.layout == .view)
  }

  @Test func nothingIsAskedOrChangedOnceAppsAreLocked() async {
    let phone = await secondSunday()
    let lockedAt = Snapshot(
      now: phone.now, calendar: phone.calendar,
      lock: LockStatus(.due, span: nil, apps: 6, unlocksLeft: 3, version: 1), sky: .toronto)
    var state = Sunday.State()
    for page in Sunday.pages where page != .sleep {
      #expect(Sunday.page(page, state, lockedAt).choiceIDs == [])
      #expect(Sunday.tap(.tap("done"), on: page, &state, lockedAt) == [])
    }
  }
}

@Suite struct SleepTabTests {
  private func tab(_ phone: Phone) -> [String] {
    phone.page = .sleep
    return phone.drawn.everything
  }

  @Test func beforeTheFirstSundayItSaysWhenTheWeekShows() async {
    let phone = await Phone()
    let said = tab(phone)
    #expect(said.contains("Your first week shows here on Sunday."))
    #expect(said.contains { $0.hasSuffix("short pages") })
    #expect(said.contains("Help with sleep"))
  }

  @Test func theWeekOfAWatchIsSaidAfterTheRows() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    let said = tab(phone)
    #expect(said.contains("This week you usually fell asleep around 11:40 pm."))
  }

  @Test func withNoWatchItSaysWhatItCannotSee() async {
    let phone = await Phone(tracker: nil)
    phone.wrote(0..<7)
    #expect(tab(phone).contains("Dusk can’t see when you sleep."))
  }

  @Test func keepingThePlanAsItIsIsNotCountedAsAChange() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.at(8, 12)
    _ = await phone.planner.send(.add(.lastCoffee), at: phone.now)
    var snapshot = phone.snapshot
    snapshot.planHistory.append(
      PlanEvent(at: phone.now, what: .kept(.earlier(lock: .init(22)))))
    let said = Sunday.page(.sleep, Sunday.State(), snapshot).everything
    let changes = snapshot.planHistory.count - 2
    #expect(said.contains("Changes and tests") && said.contains("\(changes)"))
  }

  @Test func theTestsAreOpenedFromHere() async throws {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.own.trials = Trials()
    #expect(rows(phone) == ["plan", "changes", "reviews", "help"])
    await phone.put(.tap("changes"))
    #expect(phone.opened == [PageID("tests")])
  }

  @Test func aTestThatIsOnIsThisWeeksChange() async throws {
    let phone = await Phone()
    phone.wrote(0..<7)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    trials.carryOut(
      .start(Pair(Change(.phoneInBed, at: nil), nil)), Around(phone.snapshot), using: &dice)
    try #require(trials.all.count == 1)
    phone.own.trials = trials
    phone.at(8, 13)
    #expect(rows(phone).first == "change")
    #expect(tab(phone).contains("No phone in bed"))
    await phone.put(.tap("change"))
    #expect(phone.opened == [PageID("test-running")])
  }

  @Test func aTestThatIsOnHasItsRowInTheFirstWeekToo() async throws {
    let phone = await Phone()
    phone.wrote(0..<3)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    trials.carryOut(
      .start(Pair(Change(.phoneInBed, at: nil), nil)), Around(phone.snapshot), using: &dice)
    try #require(trials.all.count == 1)
    phone.own.trials = trials
    phone.at(8, 13)
    #expect(rows(phone) == ["change", "plan", "how", "help"])
    #expect(tab(phone).contains("Your first week shows here on Sunday."))
    await phone.put(.tap("change"))
    #expect(phone.opened == [PageID("test-running")])
  }

  @Test func whereNobodyIsOfferedATestAndNothingChangedThereIsNoRow() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.own.trials = Trials()
    _ = await phone.planner.send(.set(.newBaby, true), at: phone.now)
    phone.page = .sleep
    var snapshot = phone.snapshot
    snapshot.planHistory = []
    let page = Sunday.page(.sleep, Sunday.State(), snapshot)
    #expect(!page.everything.contains("Changes and tests"))
    #expect(!page.everything.contains("This week’s change"))
  }

  /// What they said yes to is this week's change, for a week.
  @Test func aYesIsThisWeeksChangeForAWeek() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.at(8, 12)
    var snapshot = phone.snapshot
    snapshot.planHistory = [
      PlanEvent(at: phone.now, what: .changed(.earlier(lock: .init(22, 55))), why: .saidYes)
    ]
    let page = Sunday.page(.sleep, Sunday.State(), snapshot)
    #expect(page.everything.contains("This week’s change"))
    #expect(page.everything.contains { $0.hasPrefix("Lock at 10:55") })
    var state = Sunday.State()
    #expect(
      Sunday.tap(.tap("change"), on: .sleep, &state, snapshot) == [.go(PageID("why-lock"))])
    snapshot.now += 8 * 86_400
    let later = Sunday.page(.sleep, Sunday.State(), snapshot)
    #expect(!later.everything.contains("This week’s change"))
  }

  /// The line under each dot ends when they woke.
  @Test func theWeekGoesFromAsleepToAwake() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.page = .sleep
    let charts = phone.drawn.parts.compactMap {
      if case .chart(let chart) = $0 { chart } else { nil }
    }
    let marks = charts.first?.marks ?? []
    #expect(marks.contains { $0.from != nil && $0.to != nil })
    #expect(marks.allSatisfy { ($0.to ?? .max) > ($0.from ?? 0) })
  }

  @Test func onceAppsAreLockedTheTabKeepsItsWayToThePagesAboutSleep() async {
    let phone = await Phone()
    var snapshot = phone.snapshot
    snapshot.lock = LockStatus(.due, span: nil, apps: 6, unlocksLeft: 3, version: 1)
    let page = Sunday.page(.sleep, Sunday.State(), snapshot)
    let ids = page.parts.flatMap { part -> [String] in
      if case .rows(let rows) = part { rows.map(\.id) } else { [] }
    }
    #expect(ids == ["plan", "how", "help"])
  }

  private func rows(_ phone: Phone) -> [String] {
    phone.page = .sleep
    guard case .rows(let rows)? = phone.drawn.parts.last else { return [] }
    return rows.map(\.id)
  }

  @Test func whereSleepTimesStayHiddenNothingIsSaidAboutThem() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    _ = await phone.planner.send(.set(.newBaby, true), at: phone.now)
    let said = tab(phone)
    #expect(!said.contains { $0.contains("asleep") || $0.contains("can’t see") })
  }
}

@Suite struct LookingBackTests {
  private func afterFourWeeks() async -> Phone {
    let phone = await Phone()
    phone.wrote(0..<28)
    phone.at(28, 12)
    return phone
  }

  @Test func dayTwentyEightAsksAndLeadsWithNoSleepNumber() async {
    let phone = await afterFourWeeks()
    phone.page = .dayTwentyEight
    #expect(phone.drawn.title?.text == "How do you feel in the afternoons?")
    #expect(phone.drawn.everything.contains("Your apps locked on 28 of 28 nights."))
    #expect(!phone.drawn.everything.contains { $0.contains("asleep") })
  }

  @Test func stillTiredAfterFourWeeksOfSevenHoursBringsUpTheDoctor() async {
    let phone = await afterFourWeeks()
    var now = phone.snapshot
    now.facts[.sleptSevenForFourWeeks] = Fact(true, source: .told, asOf: now.now)
    var state = Sunday.State()
    let steps = Sunday.tap(
      .choose("afternoons", "tired"), on: .dayTwentyEight, &state, now)
    #expect(steps.last == .go(PageID("see-a-doctor")))
  }

  @Test func moreTiredOpensWhatIsNotWorking() async {
    let phone = await afterFourWeeks()
    phone.page = .dayTwentyEight
    await phone.put(.choose("afternoons", "tired"))
    #expect(phone.page == .notWorking)
    phone.page = .dayTwentyEight
    #expect(phone.drawn.title?.text == "Nothing to ask right now")
  }

  @Test func aMonthIsThreeSentencesAtMost() async {
    let phone = await afterFourWeeks()
    phone.at(31, 12)
    phone.page = .month
    #expect(phone.drawn.title?.text == "January")
    #expect(phone.drawn.parts.count <= 3)
  }

  @Test func nothingIsSaidAboutTwelveWeeksBeforeThereIsAnything() async {
    let phone = await afterFourWeeks()
    phone.page = .weekTwelve
    #expect(phone.drawn.title?.text == "Nothing to ask right now")
  }
}

@Suite struct TonightsLockTests {
  @Test func whatWasChosenIsSaidBackWithTonightsOwnTime() async {
    let phone = await Phone()
    phone.wrote(0..<7)
    phone.at(7, 22)
    let lock = phone.now
    phone.at(8, 7)
    phone.lock.move(tonight: Span(lock: lock, unlock: phone.now))
    phone.at(7, 12)
    phone.page = .sundayDone
    #expect(phone.drawn.title?.text.contains("10:00") == true)
  }
}
