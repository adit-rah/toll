import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import LifeChangesPages

private func rows(_ page: Page) -> [String] {
  page.parts.flatMap { part -> [String] in
    guard case .rows(let rows) = part else { return [] }
    return rows.map { row in
      guard case .opens(let value) = row.end else { return row.name.text }
      return "\(row.name.text) \(value?.text.replacingOccurrences(of: "\u{a0}", with: " ") ?? "")"
    }
  }
}

@Suite struct ShiftTimesTests {
  private let now = Snapshot.standIn()

  private func nights() -> ShiftTimes.State {
    var state = ShiftTimes.State()
    for day in [2, 3] {
      _ = ShiftTimes.tap(.tap("\(day)"), on: .shifts, &state, now)
      _ = ShiftTimes.tap(.choose("kind", "night"), on: .shiftDay, &state, now)
    }
    return state
  }

  @Test func theWeekStartsOnMondayAndEveryDayIsOff() {
    let page = ShiftTimes.page(.shifts, .init(), now)
    #expect(rows(page).first == "Monday Off")
    #expect(rows(page).last == "Sunday Off")
    #expect(page.main == nil)
    #expect(page.others.map(\.label.text) == ["Ask me each day"])
  }

  @Test func aShiftDayCanBeSaved() {
    let page = ShiftTimes.page(.shifts, nights(), now)
    #expect(rows(page).prefix(3) == ["Monday Night shift", "Tuesday Night shift", "Wednesday Off"])
    #expect(page.main?.label.text == "Next")
    #expect(page.parts.first == .words(LifeChangeWords().tapDays))
  }

  @Test func whatIsSavedHasEveryDayAndATimeForEachKind() {
    var state = nights()
    _ = ShiftTimes.tap(.time("night.asleep", TimeOfDay(9)), on: .shiftTimes, &state, now)
    let expected = Shifts(
      byWeekday: [1: .off, 2: .night, 3: .night, 4: .off, 5: .off, 6: .off, 7: .off],
      times: [
        .night: .init(asleep: TimeOfDay(9), awake: TimeOfDay(16)),
        .off: .init(asleep: TimeOfDay(23, 30), awake: TimeOfDay(8)),
      ])
    #expect(
      ShiftTimes.tap(.tap("save"), on: .shiftTimes, &state, now) == [
        .send(.plan(.shifts(expected))), .close,
      ])
  }

  private func drawn(_ state: ShiftTimes.State) -> [String] {
    ShiftTimes.page(.shiftTimes, state, now).parts.map { part in
      switch part {
      case .heading(let words): words.text
      case .timePicker(let id, _, _, _): id
      default: "?"
      }
    }
  }

  @Test func eachWheelSaysWhichEndOfSleepItIs() {
    #expect(drawn(.init()) == ["Asleep", "off.asleep", "Awake", "off.awake"])
    #expect(
      drawn(nights()) == [
        "Night shift", "Asleep", "night.asleep", "Awake", "night.awake",
        "Off", "Asleep", "off.asleep", "Awake", "off.awake",
      ])
  }

  @Test func askingEachDayOnlyRecordsThat() {
    var state = ShiftTimes.State()
    #expect(
      ShiftTimes.tap(.tap("ask"), on: .shifts, &state, now) == [
        .send(.plan(.shifts(Shifts(byWeekday: [:], times: [:], askEachDay: true)))), .close,
      ])
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    #expect(Robot(ShiftTimes.self).faults.sorted() == [])
  }
}
