import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import LifeChangesPages

private func plain(_ phrase: Phrase?) -> String? {
  phrase?.text.replacingOccurrences(of: "\u{a0}", with: " ")
}

private func rows(_ page: Page) -> [String] {
  page.parts.flatMap { part -> [String] in
    guard case .rows(let rows) = part else { return [] }
    return rows.map { row in
      guard case .opens(let value) = row.end else { return row.name.text }
      return "\(plain(row.name) ?? "") \(plain(value) ?? "")"
    }
  }
}

@Suite struct RamadanTimesTests {
  private let now = Snapshot.standIn()

  @Test func itReadsAsDrawn() {
    let page = RamadanTimes.page(.ramadan, .init(), now)
    #expect(plain(page.lead) == "Up before dawn, then back to sleep. Set your own times.")
    #expect(
      rows(page) == [
        "First day Monday, February 8", "Up for suhoor 5:10 am", "Back to sleep 6:15 am",
        "Up for the day 8:30 am", "Apps lock 11:10 pm", "Apps",
      ])
    #expect(page.main?.label.text == "Save")
  }

  @Test func theFirstDayIsTheirsToChange() {
    var state = RamadanTimes.State()
    let ninth = Night(year: 2027, month: 2, day: 9)
    let date = ninth.date(at: TimeOfDay(12), in: now.calendar) ?? .distantPast
    _ = RamadanTimes.tap(.day("day", date), on: .ramadanDay, &state, now)
    #expect(rows(RamadanTimes.page(.ramadan, state, now))[0] == "First day Tuesday, February 9")
  }

  @Test func whatIsSavedIsWhatTheySet() {
    var state = RamadanTimes.State()
    #expect(
      RamadanTimes.tap(.tap("up"), on: .ramadan, &state, now) == [.go(.ramadanTime)])
    _ = RamadanTimes.tap(.time("time", TimeOfDay(9)), on: .ramadanTime, &state, now)
    let expected = Ramadan(
      first: Night(year: 2027, month: 2, day: 8), suhoor: TimeOfDay(5, 10),
      backToSleep: TimeOfDay(6, 15), up: TimeOfDay(9), lock: TimeOfDay(23, 10),
      secondLockName: "Back to sleep")
    #expect(
      RamadanTimes.tap(.tap("save"), on: .ramadan, &state, now) == [
        .send(.plan(.ramadan(expected))), .close,
      ])
  }

  @Test func timesOutOfOrderAreNotSaved() {
    var state = RamadanTimes.State()
    state.times[.backToSleep] = TimeOfDay(5)
    #expect(RamadanTimes.page(.ramadan, state, now).main == nil)
    #expect(RamadanTimes.tap(.tap("save"), on: .ramadan, &state, now).isEmpty)
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    #expect(Robot(RamadanTimes.self).faults.sorted() == [])
  }
}
