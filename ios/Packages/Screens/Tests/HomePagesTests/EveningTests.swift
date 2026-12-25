import Foundation
import Promises
import StandIns
import Testing

@testable import HomePages

/// Free time's two buttons, and the tasks that come back in the morning.
struct HomeEveningTests {
  private let friday = Night(year: 2026, month: 12, day: 25)

  private func snapshot(at time: TimeOfDay) -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack, at: time, night: friday)
    now.tasks = [TomorrowsTask(id: UUID(), text: "Post the form", night: friday)]
    return now
  }

  private func buttons(_ page: Page) -> [String] {
    ([page.main].compactMap { $0 } + page.others).map(\.id)
  }

  private func ticks(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      guard case .rows(let rows) = part else { return [] }
      return rows.filter { if case .tick = $0.end { true } else { false } }.map(\.name.text)
    }
  }

  @Test func duringFreeTimeItCanBeAddedToOrEnded() throws {
    var now = snapshot(at: TimeOfDay(21, 45))
    let lock = try #require(now.lock.span?.lock)
    now.freeTime = DateInterval(start: now.now - 900, end: lock - 2400)
    let page = Home.page(.tonight, .init(), now)
    #expect(buttons(page) == ["add-free", "end-free"])
    #expect(page.beside)
    var state = Home.State()
    #expect(
      Home.tap(.tap("end-free"), on: .tonight, &state, now) == [.send(.evening(.endFreeTime))])
  }

  @Test func nothingIsOfferedThatWouldRunPastTheLock() throws {
    var now = snapshot(at: TimeOfDay(21, 45))
    let lock = try #require(now.lock.span?.lock)
    now.freeTime = DateInterval(start: now.now - 900, end: lock - 300)
    #expect(buttons(Home.page(.tonight, .init(), now)) == ["end-free"])
  }

  @Test func lastNightsTasksShowInTheMorningAndNotBefore() {
    #expect(ticks(Home.page(.tonight, .init(), snapshot(at: TimeOfDay(22, 50)))).isEmpty)
    var morning = snapshot(at: TimeOfDay(8))
    morning.now = morning.calendar.date(byAdding: .day, value: 1, to: morning.now) ?? morning.now
    #expect(ticks(Home.page(.tonight, .init(), morning)) == ["Post the form"])
  }
}
