import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import TasksPages

private func evening(allowed: [SystemQuestion: Bool] = [:], tasks: [String] = []) -> Snapshot {
  var now = Snapshot.standIn(at: .init(22, 50))
  now.lock = LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1)
  now.allowed = allowed
  now.tasks = tasks.map { TomorrowsTask(id: UUID(), text: $0, night: now.night) }
  return now
}

private func saved(_ steps: [PageStep]) -> [String] {
  steps.compactMap {
    if case .send(.evening(.saveTask(_, let text))) = $0 { text } else { nil }
  }
}

private func buttons(_ page: Page) -> [String] {
  page.parts.compactMap { if case .button(let button) = $0 { button.id } else { nil } }
}

private func rows(_ page: Page) -> [String] {
  page.parts.flatMap { part -> [String] in
    if case .rows(let rows) = part { rows.map(\.id) } else { [] }
  }
}

@Suite struct TasksFlowTests {
  private let both: [SystemQuestion: Bool] = [.microphone: true, .speech: true]

  private func tap(
    _ input: PageInput, _ state: inout TasksFlow.State, _ now: Snapshot, on page: PageID = .tasks
  ) -> [PageStep] {
    TasksFlow.tap(input, on: page, &state, now)
  }

  @Test func nothingIsWrongOnAnyPage() {
    #expect(Robot(TasksFlow.self).faults == [])
    #expect(WordCheck.findings(in: TasksWords.self).isEmpty)
  }

  @Test func aListIsMadeByItsPunctuation() {
    #expect(
      TaskList.items(in: "Post the form, call the bank, and then buy 1,000 nails.\n feed Ada")
        == ["Post the form", "Call the bank", "Buy 1,000 nails", "Feed Ada"])
    #expect(TaskList.items(in: " . , ") == [])
  }

  @Test func typedTasksAreSavedAsTheyMakeTheList() {
    var state = TasksFlow.State()
    let now = evening()
    _ = tap(.type("words", "Milk; post the form"), &state, now)
    let steps = tap(.tap("make"), &state, now)
    #expect(saved(steps) == ["Milk", "Post the form"])
    let ids = steps.compactMap {
      if case .send(.evening(.saveTask(let id, _))) = $0 { id } else { nil }
    }
    #expect(Set(ids).count == 2)
    #expect(steps.last == .go(.tasksList))
    #expect(state.draft == "")
  }

  @Test func speakingAsksOnceForEachThenListens() {
    var state = TasksFlow.State()
    #expect(tap(.tap("say"), &state, evening()) == [.ask(.microphone)])
    #expect(
      tap(.answered(.microphone, true), &state, evening(allowed: [.microphone: true]))
        == [.ask(.speech)])
    #expect(tap(.answered(.speech, true), &state, evening(allowed: both)) == [.listen])
    #expect(state.isListening)
    #expect(tap(.tap("stop"), &state, evening(allowed: both)) == [.stopListening])
    let steps = tap(.heard("Milk. Call the bank."), &state, evening(allowed: both))
    #expect(saved(steps) == ["Milk", "Call the bank"])
    #expect(!state.isListening)
  }

  @Test func refusedItIsStillTyped() {
    var state = TasksFlow.State()
    let now = evening(allowed: [.microphone: false])
    #expect(tap(.tap("say"), &state, now) == [])
    let page = TasksFlow.page(.tasks, state, now)
    #expect(buttons(page) == [])
    #expect(rows(page).contains("help"))
    #expect(page.parts.contains(.note(TasksWords().cannotListen)))
  }

  @Test func typeInsteadKeepsWhatWasSaid() {
    var state = TasksFlow.State()
    let now = evening(allowed: both)
    _ = tap(.tap("say"), &state, now)
    #expect(tap(.tap("type"), &state, now) == [.stopListening])
    #expect(tap(.heard("Milk"), &state, now) == [])
    #expect(state.draft == "Milk")
  }

  @Test func helpIsOnEveryPage() {
    var state = TasksFlow.State()
    let now = evening(tasks: ["Milk"])
    #expect(buttons(TasksFlow.page(.tasks, state, now)) == ["say"])
    #expect(rows(TasksFlow.page(.tasks, state, now)).contains("help"))
    #expect(rows(TasksFlow.page(.tasksList, state, now)).contains("help"))
    state.isListening = true
    #expect(rows(TasksFlow.page(.tasks, state, now)).contains("help"))
  }

  @Test func aTimeGoesToRemindersAfterAsking() throws {
    var state = TasksFlow.State()
    var now = evening(tasks: ["Milk"])
    let id = try #require(now.tasks.first).id
    #expect(tap(.choose("task", id.uuidString), &state, now, on: .tasksList) == [.go(.taskTime)])
    #expect(tap(.tap("remind"), &state, now, on: .taskTime) == [.ask(.reminders)])
    now.allowed = [.reminders: true]
    #expect(
      tap(.answered(.reminders, true), &state, now, on: .taskTime)
        == [.send(.evening(.remind(id, .init(9)))), .back])
  }
}
