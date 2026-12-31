import Alarm
import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import EarlyStartsPages

private func texts(_ page: Page) -> [String] {
  ([page.title, page.lead, page.main?.label] + page.others.map(\.label)).compactMap {
    $0?.text.replacingOccurrences(of: "\u{a0}", with: " ")
  }
}

private func tap(
  _ input: PageInput, on page: PageID, _ state: inout EarlyStarts.State, _ now: Snapshot
)
  -> [PageStep]
{
  EarlyStarts.tap(input, on: page, &state, now)
}

@Suite struct CalendarAskTests {
  private let now = Snapshot.standIn()

  @Test func itReadsAsDrawn() {
    let page = EarlyStarts.page(.askCalendar, .init(), now)
    #expect(
      texts(page) == [
        "Watch for early starts and late events?",
        "iPhone will ask for your whole calendar. Dusk keeps only start and end times.",
        "Use my calendar", "No thanks",
      ])
  }

  @Test func yesAsksIPhoneAndItsAnswerClosesThePage() {
    var state = EarlyStarts.State()
    #expect(tap(.tap("use"), on: .askCalendar, &state, now) == [.ask(.calendar)])
    for said in [true, false] {
      #expect(tap(.answered(.calendar, said), on: .askCalendar, &state, now) == [.close])
    }
  }

  @Test func aNoIsKeptAndNotAskedAgain() throws {
    var state = EarlyStarts.State()
    let steps = tap(.tap("no"), on: .askCalendar, &state, now)
    var after = now
    guard case .send(.own(let command)) = try #require(steps.first) else {
      Issue.record("the no is kept")
      return
    }
    let kept = after.own.keepCalendarAnswer(command)
    #expect(kept)
    #expect(!after.mayAskForCalendar)
    #expect(EarlyStarts.page(.askCalendar, .init(), after).main == nil)
    #expect(steps.last == .close)
  }

  @Test func aNoWithAnEarlyStartGoesOnToItsTimes() {
    var early = now
    let morning = early.usual?.byWeekday[early.night.weekday(in: early.calendar)]?.unlock
    early.own[.alarm] = AlarmChoices(
      once: .init(early.night, morning.map { TimeOfDay($0.hour - 1, $0.minute) }))
    var state = EarlyStarts.State()
    #expect(tap(.tap("no"), on: .askCalendar, &state, early).last == .go(.startEarly))
  }

  @Test(arguments: [true, false])
  func onceIPhoneHasAnsweredItIsNotAsked(said: Bool) {
    let answered = Snapshot.standIn(allowed: [.calendar: said])
    var state = EarlyStarts.State()
    #expect(EarlyStarts.page(.askCalendar, state, answered).main == nil)
    #expect(tap(.tap("use"), on: .askCalendar, &state, answered) == [.close])
  }
}

@Suite struct StartEarlyTests {
  private let now = Snapshot.standIn()

  @Test func itReadsAsDrawnAndSetIsOfferedOnceADayIsTicked() {
    var state = EarlyStarts.State()
    let empty = EarlyStarts.page(.startEarly, state, now)
    #expect(empty.main == nil)
    #expect(texts(empty) == ["Which days do you start early?"])
    #expect(empty.parts.contains(.rows([Row("weekly", EarlyStartWords().changesWeekly)])))
    _ = tap(.choose("days", "3"), on: .startEarly, &state, now)
    let page = EarlyStarts.page(.startEarly, state, now)
    #expect(page.main?.label.text == "Set those times")
    _ = tap(.choose("days", "3"), on: .startEarly, &state, now)
    #expect(EarlyStarts.page(.startEarly, state, now).main == nil)
  }

  @Test func onlyTheNightsBeforeThoseMorningsChange() throws {
    let usual = try #require(now.usual)
    var state = EarlyStarts.State()
    // Tuesday and Thursday mornings: Monday and Wednesday nights.
    for day in ["3", "5"] { _ = tap(.choose("days", day), on: .startEarly, &state, now) }
    _ = tap(.time("unlock", TimeOfDay(5, 30)), on: .startEarlyTimes, &state, now)
    let steps = tap(.tap("save"), on: .startEarlyTimes, &state, now)
    guard case .send(.plan(.lockTimes(let hours))) = try #require(steps.first) else {
      Issue.record("the times are sent")
      return
    }
    for day in 1...7 {
      if [2, 4].contains(day) {
        #expect(hours.byWeekday[day]?.unlock == TimeOfDay(5, 30))
        #expect(hours.byWeekday[day]?.lock == usual.byWeekday[2]?.lock)
        #expect(hours.byWeekday[day]?.byHand == true)
      } else {
        #expect(hours.byWeekday[day] == usual.byWeekday[day])
      }
    }
  }

  @Test func aLockThatEndsWhenItStartsIsNotSent() {
    var state = EarlyStarts.State()
    _ = tap(.choose("days", "2"), on: .startEarly, &state, now)
    _ = tap(.time("lock", TimeOfDay(7)), on: .startEarlyTimes, &state, now)
    _ = tap(.time("unlock", TimeOfDay(7)), on: .startEarlyTimes, &state, now)
    #expect(tap(.tap("save"), on: .startEarlyTimes, &state, now).isEmpty)
  }

  @Test func shiftsAreOneTapAway() {
    var state = EarlyStarts.State()
    #expect(tap(.tap("weekly"), on: .startEarly, &state, now) == [.go(.shifts)])
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    let robot = Robot(EarlyStarts.self)
    #expect(robot.faults.sorted() == [])
  }
}

@Suite struct EarlyStartWordTests {
  @Test func theWordsKeepToTheRules() {
    #expect(WordCheck.findings(in: EarlyStartWords.self).isEmpty)
  }
}
