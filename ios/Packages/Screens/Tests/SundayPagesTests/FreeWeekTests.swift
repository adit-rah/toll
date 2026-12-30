import Foundation
import Pages
import Promises
import Testing
import Words

@testable import SundayPages

/// Sunday on how free time went, and on unlocks.
@Suite struct FreeWeekTests {
  /// Day 14 is a Sunday. `minutes` are for the nights before it, the newest last.
  private func shown(_ minutes: [Int], asks: [PlanQuestion] = [], day: Int = 14) async -> Phone {
    let phone = await Phone()
    phone.wrote(0..<14)
    await phone.reviewed(7)
    phone.at(day, 12)
    phone.freeTime = minutes.enumerated().map {
      FreeMinutes(night: phone.night(14 - minutes.count + $0.offset), minutes: $0.element)
    }
    phone.asks = asks
    return phone
  }

  /// Sunday to Saturday: 6 hours, then the same with 2 more on Tuesday and Saturday.
  private let before = [30, 20, 10, 40, 20, 60, 60]
  private let week = [30, 20, 100, 40, 20, 60, 90]

  @Test func theFirstPageSaysHowMuchThereWas() async {
    let phone = await shown(before + week)
    let said = phone.drawn.everything
    #expect(said.contains("You had 6 hours of free time."))
    #expect(
      said.contains(
        "That’s 2 hours more than last week, mostly on Tuesday and Saturday."))
    #expect(said.contains("1 of 3") || said.contains("1 of 4"))
    let chart = phone.drawn.parts.compactMap { part -> Chart? in
      if case .chart(let chart) = part { chart } else { nil }
    }.first
    #expect(chart?.kind == .bars)
    #expect(chart?.marks.map(\.from) == week.map { $0 as Int? })
    #expect(
      chart?.marks.map { $0.value != nil } == [false, false, true, false, false, false, true])
    await phone.put(.tap("next"))
    #expect(phone.page == .sundayWeek)
    #expect(phone.drawn.everything.contains { $0.hasPrefix("Your apps locked on ") })
  }

  @Test func lessAndTheSameAreSaidPlainly() async {
    let less = await shown(week + before)
    #expect(less.drawn.everything.contains("That’s 2 hours less than last week."))
    let same = await shown(week + week)
    #expect(same.drawn.everything.contains("That’s the same as last week."))
  }

  @Test func withoutLastWeekNothingIsCompared() async {
    let phone = await shown(week)
    #expect(phone.drawn.everything.contains("You had 6 hours of free time."))
    #expect(!phone.drawn.everything.contains { $0.contains("last week,") })
  }

  /// Five evenings are enough, and a missing one is an empty day, never a day with none.
  @Test func fiveKnownEveningsAreShownAndTheRestLeftEmpty() async {
    let phone = await shown(before + week)
    phone.freeTime.removeAll { [phone.night(8), phone.night(11)].contains($0.night) }
    let chart = phone.drawn.parts.compactMap { part -> Chart? in
      if case .chart(let chart) = part { chart } else { nil }
    }.first
    #expect(chart?.marks.map(\.from) == [30, nil, 100, 40, nil, 60, 90])
    #expect(phone.drawn.everything.contains("You had 5 h 20 min of free time."))
    // Last week has those two days, so the weeks aren't the same days.
    #expect(!phone.drawn.everything.contains { $0.contains("last week") })
    phone.freeTime.removeAll { [phone.night(1), phone.night(4)].contains($0.night) }
    #expect(phone.drawn.everything.contains { $0.contains("more than last week") })
  }

  @Test func fourEveningsAreTooFew() async {
    let phone = await shown(Array(week.suffix(4)))
    #expect(!phone.drawn.everything.contains { $0.contains("free time") })
    await phone.put(.tap("next"))
    #expect(phone.page != .sundayWeek)
  }

  @Test func itSaysHowMuchOfItWasWellSpentFromWhatWasAnswered() async {
    let phone = await shown(week)
    #expect(!phone.drawn.everything.contains { $0.contains("well spent") })
    phone.freeTime = phone.freeTime.enumerated().map { index, one in
      FreeMinutes(
        night: one.night, minutes: one.minutes, well: index < 3 ? index != 1 : nil)
    }
    #expect(phone.drawn.everything.contains("2 of 3 well spent"))
  }

  @Test func unlocksAreAskedAboutFromFridayToSunday() async {
    for (day, asked) in [(14, true), (19, true), (20, true), (15, false), (18, false)] {
      let phone = await shown([], asks: [.unlockedOften], day: day)
      await phone.put(.tap("next"))
      #expect((phone.page == .sundayUnlocks) == asked, "day \(day)")
    }
  }

  @Test func anotherTimeOpensTheLockAndTheAnswerIsKept() async {
    let phone = await shown([], asks: [.unlockedOften])
    await phone.put(.tap("next"))
    #expect(phone.drawn.everything.contains("Would another time or other apps fit better?"))
    #expect(phone.drawn.choiceIDs == ["time", "apps", "keep"])
    await phone.put(.choose("unlocks", "time"))
    #expect(phone.opened.last == .nightLock)
    #expect(!phone.planner.questions(at: phone.now).contains(.unlockedOften))
  }

  /// Home's question opens a page with the same answers, on any day.
  @Test func homesQuestionHasTheSameAnswers() async {
    let phone = await shown([], asks: [.unlockedOften], day: 16)
    phone.page = .askUnlocks
    #expect(phone.drawn.everything.contains("Would another time or other apps fit better?"))
    #expect(phone.drawn.choiceIDs == ["time", "apps", "keep"])
    await phone.put(.choose("unlocks", "apps"))
    #expect(phone.opened.last == .nightLock)
    #expect(!phone.planner.questions(at: phone.now).contains(.unlockedOften))
  }

  @Test func theEarlierNightSaysWhenToGoToBed() async {
    let phone = await shown([])
    await phone.put(.tap("next"))
    await phone.put(.choose("awake", "no"))
    #expect(
      phone.drawn.everything.contains { $0.hasSuffix("Go to bed when you feel sleepy.") })
  }

  @Test func notesForAnAppointmentAreReachedFromTheSleepTab() async {
    let phone = await shown([])
    phone.page = .sleep
    #expect(phone.drawn.everything.contains("Notes for your appointment"))
    await phone.put(.tap("notes"))
    #expect(phone.opened.last == .doctorNotes)
  }
}
