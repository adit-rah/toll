import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

/// Free time while it's on, and the tasks that come back in the morning.
@Suite struct HomeEveningTests {
  private let friday = Night(year: 2026, month: 12, day: 25)

  private func snapshot(at time: TimeOfDay) -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack, at: time, night: friday)
    now.tasks = [TomorrowsTask(id: UUID(), text: "Post the form", night: friday)]
    return now
  }

  @Test func freeTimeIsTheFirstLineAndOpensItsOwnPage() throws {
    var now = snapshot(at: TimeOfDay(21, 45))
    var state = Home.State()
    #expect(home(now).rowLines.first == "Now Free time until 10:30")
    #expect(home(now).said == "Apps lock at 11:10 pm")
    #expect(Home.tap(.tap("freeTime"), on: .tonight, &state, now) == [.go(.addFreeTime)])
    // As they've changed it, not as the plan has it.
    let free = try #require(now.freeTime)
    now.freeTime = DateInterval(start: free.start, end: free.end.addingTimeInterval(600))
    #expect(home(now).rowLines.first == "Now Free time until 10:40")
    // Also when it's no line of their plan: this is where it's ended.
    now.tonight = nil
    #expect(home(now).rowLines.first == "Now Free time until 10:40")
    let before = snapshot(at: TimeOfDay(20, 0))
    #expect(home(before).rowLines.first == "9:30 pm Free time")
    #expect(Home.tap(.tap("freeTime"), on: .tonight, &state, before) == [.go(.freeTime)])
  }

  @Test func lastNightsTasksShowInTheMorningAndNotBefore() {
    #expect(!home(snapshot(at: TimeOfDay(22, 50))).rowLines.contains("Today 1 task"))
    // The morning of the same night: nights run noon to noon.
    #expect(home(snapshot(at: TimeOfDay(8))).rowLines.first == "Today 1 task")
  }

  @Test func theirPageTicksThemAndKeepsThemFromNoon() throws {
    var now = snapshot(at: TimeOfDay(8))
    let task = try #require(now.tasks.first)
    var state = TonightSheets.State()
    let page = sheet(.todaysTasks, now)
    #expect(page.rowLines == [" Post the form"] && page.buttons == [])
    // A row with a tick says what it turns to, and the task becomes that, also on a second tap.
    let row = try #require(page.rows.first)
    #expect(row.end == .tick(false))
    let ticked = TonightSheets.tap(.toggle(row.id, true), on: .todaysTasks, &state, now)
    #expect(ticked == [.send(.evening(.tick(task.id, true)))])
    now.now = now.now.addingTimeInterval(5 * 3600)
    #expect(sheet(.todaysTasks, now).buttons == ["Keep for tomorrow"])
    let keep = TonightSheets.tap(.tap("keep-tasks"), on: .todaysTasks, &state, now)
    #expect(keep == [.send(.evening(.keepForTomorrow(task.id))), .close])
    // All done: nothing is left on home, and the page still shows them.
    now.tasks = [TomorrowsTask(id: task.id, text: task.text, night: friday, done: true)]
    #expect(!home(now).rows.contains { $0.id == "tasks" })
    #expect(sheet(.todaysTasks, now).rows.map(\.end) == [.tick(true)])
    let again = TonightSheets.tap(.toggle(row.id, true), on: .todaysTasks, &state, now)
    #expect(again == [.send(.evening(.tick(task.id, true)))])
    let undone = TonightSheets.tap(.toggle(row.id, false), on: .todaysTasks, &state, now)
    #expect(undone == [.send(.evening(.tick(task.id, false)))])
  }
}
