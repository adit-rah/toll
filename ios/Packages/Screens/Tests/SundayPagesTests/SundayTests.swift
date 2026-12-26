import Foundation
import Promises
import Testing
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
    #expect(phone.drawn.everything.contains("Your apps locked on 6 of 6 nights."))
  }

  @Test func tooFewNightsSayWhenTheFirstWeekShows() async {
    let phone = await Phone()
    phone.wrote(0..<3)
    #expect(phone.drawn.everything.contains("Your first week shows here on Sunday."))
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
    #expect(said.contains("7 stops, at your own times"))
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
    // The note sits in its card, and the last rows follow it.
    let kinds = phone.drawn.parts.map {
      switch $0 {
      case .rows: "rows"
      case .card: "card"
      default: "other"
      }
    }
    #expect(kinds == ["rows", "card", "rows"])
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
    #expect(said.contains { $0.hasPrefix("\(changes) change") })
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

@Suite struct FreeWeekTests {
  /// Two weeks of evenings, the later one longer on Tuesday and Saturday.
  private func week() async -> (Phone, Snapshot) {
    let phone = await Phone()
    await phone.reviewed(7)
    phone.wrote(0..<14)
    phone.at(14, 12)
    var snapshot = phone.snapshot
    snapshot.freeNights = (0..<14).map { day in
      let extra = day >= 7 && (day % 7 == 2 || day % 7 == 6) ? 60 : 0
      return FreeNight(phone.night(day), minutes: day >= 7 && day % 7 == 0 ? 60 : 30 + extra)
    }
    return (phone, snapshot)
  }

  @Test func theWeeksHoursComeFirstWithTheDaysThatMadeTheDifference() async {
    let (_, snapshot) = await week()
    let page = Sunday.page(.sunday, Sunday.State(), snapshot)
    let said = page.everything
    #expect(said.contains("You had 6 hours of free time."))
    #expect(said.contains { $0.hasSuffix("than last week, mostly on Tuesday and Saturday.") })
    var state = Sunday.State()
    let steps = Sunday.tap(.tap("next"), on: .sunday, &state, snapshot)
    #expect(steps == [.go(.sundayHeld)])
    let held = Sunday.page(.sundayHeld, state, snapshot)
    #expect(held.everything.contains { $0.hasPrefix("2 of ") })
  }

  @Test func withNothingKnownOfTheWeekItStartsWithWhatHeld() async {
    var (_, snapshot) = await week()
    snapshot.freeNights = []
    let page = Sunday.page(.sunday, Sunday.State(), snapshot)
    #expect(!page.everything.contains { $0.contains("free time") })
  }
}
