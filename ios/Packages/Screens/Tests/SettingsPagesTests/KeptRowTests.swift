import Foundation
import Pages
import Promises
import StandIns
import Testing
import TheDay
import Trials

@testable import SettingsPages

/// The rows about what other parts keep: tests, the work calendar, free time, tasks and big days.
@Suite struct KeptRowTests {
  static let ramadan = Ramadan(
    first: Night(year: 2027, month: 2, day: 8), suhoor: TimeOfDay(5), backToSleep: TimeOfDay(5, 50),
    up: TimeOfDay(8), lock: TimeOfDay(22, 30), secondLockName: "Morning")

  static func row(_ row: KnownRow, _ now: Snapshot) -> String? {
    let rows = WorkedOut.page(.workedOut, .init(), now).rows
    return rows.firstIndex { $0.id == row.id }.map {
      WorkedOut.page(.workedOut, .init(), now).rowLines[$0]
    }
  }

  static func delete(_ row: KnownRow, _ now: Snapshot) -> (steps: [PageStep], undo: [PageStep]?) {
    var state = WorkedOut.State(row: row)
    let steps = WorkedOut.tap(.tap("delete"), on: .known, &state, now)
    return (steps, state.undo?.steps)
  }

  static func sent<C: Decodable>(_ steps: [PageStep], to part: String, as: C.Type) -> [C] {
    steps.compactMap {
      guard case .send(.own(let command)) = $0 else { return nil }
      return command.read(as: C.self, for: part)
    }
  }

  static func tested(_ now: Snapshot) -> Snapshot {
    var now = now
    now.facts[.recentSleepStarts] = Fact(
      [SleepStart(now.night.adding(-1, in: now.calendar), TimeOfDay(23, 40))],
      source: .measured(nights: 1), asOf: now.now)
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    trials.carryOut(.start(Pair(Change(.reading), nil)), Around(now), using: &dice)
    now.own.trials = trials
    return now
  }

  @Test func theirTestsAreSeenAndDeletedWithTheirNights() {
    var now = Self.tested(at(18, 20))
    #expect(now.own.trials?.all.count == 1)
    #expect(Self.row(.test, now) == "Your tests / From your nights / 1")
    #expect(WorkedOut.page(.known, .init(row: .test), now).main?.label.text == "Open the list")
    var state = WorkedOut.State(row: .test)
    #expect(WorkedOut.tap(.tap("change"), on: .known, &state, now) == [.go(PageID("tests"))])
    let (steps, undo) = Self.delete(.test, now)
    #expect(Self.sent(steps, to: TrialCommand.part, as: TrialCommand.self) == [.forget])
    #expect(steps.contains(.send(.plan(.told(question: "test", answers: ["off"])))))
    #expect(steps.asked == [.forget(fact: "told.test")] && undo == nil)

    now.facts[.testRunning] = Fact(true, source: .told, asOf: now.now)
    #expect(Self.row(.test, now) == "Your tests / You started it / Running")
    // Deleted, nothing is left to show, whatever the plan was told before.
    now.facts[.testRunning] = Fact(false, source: .told, asOf: now.now)
    now.own.trials = Trials()
    now.tell([.test: ["on"]])
    #expect(Self.row(.test, now) == nil)
  }

  /// The nights are still kept, so they can still be deleted, and no page of tests is offered.
  @Test func afterAYesTheTestsCanStillBeDeletedAndNoneIsSaidToRun() {
    var now = Self.tested(at(18, 20))
    now.situation.insert(.healthCaution)
    now.facts[.testRunning] = Fact(true, source: .told, asOf: now.now)
    #expect(Self.row(.test, now) == "Your tests / From your nights / 1")
    #expect(WorkedOut.page(.known, .init(row: .test), now).buttons == ["Delete"])
  }

  @Test func theWorkCalendarIsNamedAndForgotten() {
    var now = at(18, 20)
    #expect(Self.row(.workCalendar, now) == nil)
    now.own.day = DayNow()
    #expect(Self.row(.workCalendar, now) == nil)
    var kept = DayKept()
    kept.carryOut(.pick(.calendar("w")), at: now.now, in: now.calendar)
    now.own.day = DayNow(kept: kept, calendars: [NamedCalendar(id: "w", name: "Team")])
    now.allowed[.calendar] = true
    #expect(Self.row(.workCalendar, now) == "Which calendar is work? / You told Dusk / Team")
    let page = WorkedOut.page(.known, .init(row: .workCalendar), now)
    #expect(page.buttons == ["Change my answer", "Delete"])
    let (steps, undo) = Self.delete(.workCalendar, now)
    #expect(Self.sent(steps, to: DayCommand.part, as: DayCommand.self) == [.forget])
    #expect(
      Self.sent(undo ?? [], to: DayCommand.part, as: DayCommand.self) == [.pick(.calendar("w"))])
    // iPhone doesn't let the app look any more: the name isn't known, and the page has no list.
    now.allowed[.calendar] = false
    now.own.day = DayNow(kept: kept)
    #expect(Self.row(.workCalendar, now) == "Which calendar is work? / You told Dusk / Answered")
    #expect(WorkedOut.page(.known, .init(row: .workCalendar), now).buttons == ["Delete"])
    kept.carryOut(.pick(.none), at: now.now, in: now.calendar)
    now.own.day = DayNow(kept: kept)
    #expect(
      Self.row(.workCalendar, now) == "Which calendar is work? / You told Dusk / None of these")
  }

  @Test func whatTheySaidOfFreeTimeIsCountedAndDeleted() {
    var now = at(18, 20)
    now.facts[.freeTimeWas] = Fact([true, false, true], source: .told, asOf: now.now)
    #expect(Self.row(.freeTime, now) == "Free time / You told Dusk / 2 of 3 well spent")
    #expect(Self.delete(.freeTime, now).steps == [.send(.evening(.forgetFreeTime)), .back])
  }

  @Test func theirTasksAreReadInFullAndCanComeBackTheSameEvening() {
    var now = at(18, 20)
    let one = TomorrowsTask(id: UUID(), text: "Pay the bill", night: now.night)
    let two = TomorrowsTask(
      id: UUID(), text: "Call Ana", night: now.night, done: true, time: TimeOfDay(9))
    now.tasks = [one, two]
    #expect(Self.row(.tasks, now) == "Tomorrow’s tasks / You told Dusk / 2 tasks")
    let page = WorkedOut.page(.known, .init(row: .tasks), now)
    #expect(page.rowLines == ["Pay the bill", "Call Ana"])
    #expect(page.buttons == ["Open the list", "Delete"])
    #expect(page.texts == [])
    // One was given a time, and the app may no longer reach what it wrote in Reminders.
    now.allowed[.reminders] = false
    #expect(
      WorkedOut.page(.known, .init(row: .tasks), now).texts == [
        "Reminders is off for Dusk, so reminders made for these stay there."
      ])
    let (steps, undo) = Self.delete(.tasks, now)
    #expect(
      steps == [
        .send(.evening(.deleteTask(one.id))), .send(.evening(.deleteTask(two.id))), .back,
      ])
    #expect(
      undo == [
        .send(.evening(.saveTask(id: one.id, text: "Pay the bill"))),
        .send(.evening(.saveTask(id: two.id, text: "Call Ana"))),
        .send(.evening(.remind(two.id, TimeOfDay(9)))), .send(.evening(.tick(two.id, true))),
      ])
    // Yesterday evening's would come back for tomorrow, so they don't.
    now.tasks[0].night = now.night.adding(-1, in: now.calendar)
    #expect(Self.delete(.tasks, now).undo == nil)
    now.lock = locked().lock
    #expect(WorkedOut.page(.known, .init(row: .tasks), now).main == nil)
  }

  @Test func daysThatAreDifferentEndWhenTheyreDeleted() {
    var now = at(18, 20)
    let first = now.night.adding(10, in: now.calendar)
    let last = first.adding(2, in: now.calendar)
    now.facts[.comingUp] = Fact(ComingUp(first: first, last: first), source: .told, asOf: now.now)
    #expect(Self.row(.bigDay, now)?.contains(" to ") == false)
    now.facts[.comingUp] = Fact(ComingUp(first: first, last: last), source: .told, asOf: now.now)
    #expect(
      Self.row(.bigDay, now) == "Your big day / You told Dusk / January 2 to January 4")
    let big = Self.delete(.bigDay, now)
    #expect(big.steps.contains(.send(.plan(.set(.somethingBig, false)))))
    #expect(big.undo == [.send(.plan(.comingUp(first: first, last: last)))])

    now.facts[.ramadan] = Fact(Self.ramadan, source: .told, asOf: now.now)
    #expect(Self.row(.ramadan, now) == "Ramadan / You told Dusk / From February 8")
    let page = WorkedOut.page(.known, .init(row: .ramadan), now)
    #expect(page.buttons == ["Change the times", "Delete"])
    let fast = Self.delete(.ramadan, now)
    #expect(fast.steps == [.send(.plan(.set(.ramadan, false))), .back])
    #expect(fast.undo == [.send(.plan(.ramadan(Self.ramadan)))])
  }
}
