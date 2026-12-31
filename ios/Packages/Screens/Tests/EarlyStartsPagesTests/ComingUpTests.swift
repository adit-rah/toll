import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import EarlyStartsPages

private func plain(_ phrase: Phrase?) -> String {
  phrase?.text.replacingOccurrences(of: "\u{a0}", with: " ") ?? ""
}

private func read(_ page: Page) -> [String] {
  [plain(page.title)]
    + page.parts.flatMap { part -> [String] in
      switch part {
      case .heading(let words), .words(let words): [plain(words)]
      case .rows(let rows):
        rows.map {
          "\(plain($0.time)) \(plain($0.name))" + ($0.detail.map { ", " + plain($0) } ?? "")
        }
      default: []
      }
    }
}

@Suite struct ComingUpDayTests {
  private var now: Snapshot {
    var now = Snapshot.standIn()
    now.facts[.comingUpTimes] = Fact(
      ComingUpTimes(
        tasks: TimeOfDay(22, 20), weekendTasks: TimeOfDay(23, 0), secondAlarm: TimeOfDay(6, 35),
        weekendSecondAlarm: TimeOfDay(8, 5)),
      source: .told, asOf: now.now)
    return now
  }
  private let january7 = Night(year: 2027, month: 1, day: 7)

  private func chosen(_ now: Snapshot, _ night: Night) -> ComingUpDay.State {
    var state = ComingUpDay.State()
    let date = night.date(at: TimeOfDay(12), in: now.calendar) ?? .distantPast
    _ = ComingUpDay.tap(.day("day", date), on: .comingUpPick, &state, now)
    return state
  }

  @Test func theDayShowsThePlansTimes() {
    let page = ComingUpDay.page(.comingUpDay, chosen(now, january7), now)
    let shown = read(page)
    #expect(
      shown.prefix(5) == [
        "Thursday, January 7", "Until then",
        "Your usual plan. No tests, suggestions or questions.", "Wednesday night",
        "10:20 pm Write tomorrow’s tasks, 30 minutes earlier than usual",
      ])
    #expect(shown.contains("11:10 pm 6 apps lock, Your usual time"))
    #expect(page.main?.label.text == "Save")
    #expect(page.parts.last == .rows([Row("change", EarlyStartWords().changeTheDay)]))
    #expect(page.others.isEmpty)
  }

  @Test func theNightBeforeASaturdayUsesTheWeekendsTimes() {
    let saturday = Night(year: 2027, month: 1, day: 9)
    let shown = read(ComingUpDay.page(.comingUpDay, chosen(now, saturday), now))
    #expect(shown.contains("11:00 pm Write tomorrow’s tasks, 30 minutes earlier than usual"))
  }

  @Test func saveSendsThatDay() {
    var state = chosen(now, january7)
    #expect(
      ComingUpDay.tap(.tap("save"), on: .comingUpDay, &state, now) == [
        .send(.plan(.comingUp(first: january7, last: january7))), .close,
      ])
  }

  @Test func everyKindLeadsToTheDay() {
    for kind in ["exam", "race", "flight", "first", "other"] {
      var state = ComingUpDay.State()
      #expect(
        ComingUpDay.tap(.choose("kind", kind), on: .comingUp, &state, now) == [.go(.comingUpPick)])
    }
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    #expect(Robot(ComingUpDay.self).faults.sorted() == [])
  }
}
