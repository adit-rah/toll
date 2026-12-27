import Foundation
import Promises
import Testing

@testable import HomePages
@testable import LockRules
@testable import LockSettingsPages

/// Daytime locks holding, on the real lock: what it does, and what Home says of it.
@Suite struct RealDayHoldTests {
  let study = UUID()
  let work = UUID()

  private func save(
    _ lived: Lived, _ id: UUID, _ name: String, _ from: TimeOfDay, _ to: TimeOfDay
  ) {
    lived.send(
      .saveDaytime(
        DaytimeLock(id: id, name: name, weekdays: Set(1...7), from: from, to: to)))
  }

  private func says(_ page: Page) -> [String] {
    // A time is written with spaces that don't break.
    let lines: [String] = page.parts.compactMap {
      switch $0 {
      case .bigTime(_, _, let below, _, _): below?.text
      case .note(let note): note.text
      default: nil
      }
    }
    return lines.map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
  }

  private func offers(_ page: Page) -> [String] {
    var ids: [String] = []
    for case .choices(_, let choices, _, _) in page.parts { ids += choices.map(\.id) }
    return ids
  }

  @Test func twoLocksInOneDayEachHoldAndEnd() throws {
    let lived = try Lived.setUp()
    save(lived, study, "Study", .init(9), .init(12))
    save(lived, work, "Work", .init(13), .init(17))
    lived.use(to: try lived.date(8, 10))
    #expect(lived.isShut && says(lived.home) == ["Study is on until noon."])
    #expect(offers(lived.home) == ["unlock"])
    lived.use(to: try lived.date(8, 12, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 14))
    #expect(lived.isShut && says(lived.home) == ["Work is on until 5:00 pm."])
    lived.use(to: try lived.date(8, 17, 1))
    #expect(!lived.isShut)
  }

  @Test func whereOneTouchesTheNightTheNightIsWhatsSaid() throws {
    let lived = try Lived.setUp()
    save(lived, study, "Study", .init(22), .init(23, 30))
    lived.use(to: try lived.date(7, 22, 30))
    #expect(says(lived.home) == ["Study is on until 11:30 pm."])
    lived.use(to: try lived.date(7, 23, 15))
    #expect(!says(lived.home).contains { $0.hasPrefix("Study") })
    #expect(offers(lived.home) == ["sleep-help", "unlock"])
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut)
  }

  @Test func skippingTodayLeavesTomorrow() throws {
    let lived = try Lived.setUp()
    save(lived, study, "Study", .init(15), .init(16))
    lived.send(.skipDaytimeToday(study))
    lived.use(to: try lived.date(7, 15, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 15, 30))
    #expect(lived.isShut)
  }

  /// The lock keeps what it holds: a deletion made then starts when its hours end.
  @Test func deletingOneThatHoldsOpensItsAppsWhenItsHoursEndAndNeverLater() throws {
    let lived = try Lived.setUp()
    save(lived, study, "Study", .init(15), .init(16))
    lived.use(to: try lived.date(7, 15, 30))
    #expect(lived.send(.deleteDaytime(study))?.isFromMorning == true)
    lived.use(to: try lived.date(7, 16, 1))
    #expect(!lived.isShut && lived.book.daytime.isEmpty)
    lived.use(to: try lived.date(8, 15, 30))
    #expect(!lived.isShut)
  }

  @Test func inAnotherTimeZoneItKeepsItsHoursOnTheClockThere() throws {
    let lived = try Lived.setUp()
    save(lived, study, "Study", .init(9), .init(12))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Vancouver"))
    lived.use(to: try lived.date(8, 8, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 9, 30))
    #expect(lived.isShut && says(lived.home) == ["Study is on until noon."])
    lived.use(to: try lived.date(8, 12, 1))
    #expect(!lived.isShut)
  }

  @Test func aLocksOwnAppsAreKeptAndCounted() throws {
    let lived = try Lived.setUp()
    let apps = AppChoice(data: Data([2]), count: 3)
    var state = LockSettings.State()
    _ = LockSettings.tap(.tap("add"), on: PageID("locked-apps"), &state, lived.shown)
    let steps = LockSettings.tap(.tap("day-apps"), on: .daytimeLock, &state, lived.shown)
    guard case .chooseApps(let id)? = steps.first else {
      Issue.record("Apps asks for nothing")
      return
    }
    lived.send(.choose(apps, for: id))
    _ = LockSettings.tap(.choseApps(id, 3), on: .daytimeLock, &state, lived.shown)
    #expect(rowValue(state, lived) == "3")
    save(lived, id, "Study", .init(9), .init(12))
    #expect(lived.book.ownApps(of: id) == apps && lived.status.daytimeApps[id] == 3)
  }

  private func rowValue(_ state: LockSettings.State, _ lived: Lived) -> String? {
    let page = LockSettings.page(.daytimeLock, state, lived.shown)
    for case .rows(let rows) in page.parts {
      for row in rows where row.id == "day-apps" {
        if case .opens(let value) = row.end { return value?.text }
      }
    }
    return nil
  }
}
