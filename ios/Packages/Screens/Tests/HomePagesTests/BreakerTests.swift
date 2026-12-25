import Foundation
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct HomeBreakerTests {
  /// Sleeps by day, locks at 8:30 am. Skipped at 7, then changes their mind at 1 pm.
  @Test func lockAfterAllDoesSomethingForSomeoneWhoSleepsByDay() async {
    let person = People.shiftWorker
    let lock = StandInLock(person)
    let morning = Snapshot.standIn(person, at: TimeOfDay(7, 0))
    _ = await lock.send(.skipTonight, at: morning.now)
    let afternoon = Snapshot.standIn(
      person, at: TimeOfDay(13, 0), night: morning.night.adding(1, in: person.calendar))
    let now = snapshot(lock, afternoon)
    #expect(now.lock.state == .skipped)
    let offered = home(now).main?.label.text.plain ?? "nothing"
    var state = Home.State()
    for case .send(.lock(let command)) in Home.tap(
      .tap("after-all"), on: .tonight, &state, now)
    {
      _ = await lock.send(command, at: now.now)
    }
    let after = lock.status(at: now.now).state
    #expect(offered == "nothing" || after != .skipped, "\(offered) left it \(after)")
  }

  /// Locked later (11:40), then locked by hand at 10. Ending that goes back to 11:40, not 11:10.
  @Test func endingAnEarlyLockNamesTheTimeItReallyLocksAgain() async throws {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockLater(moment(23, 40)), at: moment(20, 0))
    _ = await lock.send(.lockNow(from: .app), at: moment(22, 0))
    let page = sheet(.endEarly, snapshot(lock, at(22, 5)))
    var said: [String] = []
    for case .choices(_, let choices, _, _) in page.parts {
      said += choices.map(\.name.text.plain)
    }
    _ = await lock.send(.endEarlyLock, at: moment(22, 5))
    let next = try #require(lock.status(at: moment(22, 7)).span?.lock)
    #expect(next == moment(23, 40))
    #expect(!said.contains("Unlock until 11:10 pm"), "\(said)")
  }

  @Test(arguments: [LockState.paused(.chosen, until: nil), .away, .broken(.accessOff)])
  func noLockReminderIsComingUpWhenNothingWillLock(_ state: LockState) {
    let rows = home(at(18, 0, state: state)).rows.map(\.id)
    #expect(!rows.contains("reminder"), "\(rows)")
  }

  /// "Lock later, or skip tonight" is offered when the lock is overdue to start.
  @Test func theLaterPageIsNeverAQuestionWithNoAnswers() {
    let now = at(23, 45, state: .due)
    // Once the lock is due, later isn't offered. A page left open until then says why.
    #expect(!sheet(.tonightWhy, now).buttons.contains("Lock later, or skip tonight"))
    let page = sheet(.lockLater, now)
    #expect(!page.choiceIDs.isEmpty || page.lead != nil, "\(page.title?.text ?? "") and nothing")
  }

  /// Locks at 1:30 am. The clocks jump from 2 to 3 that night.
  @Test func theWheelsTimeIsTheTimeSavedAcrossTheClockChange() {
    let night = Night(year: 2027, month: 3, day: 13)
    var now = Snapshot.standIn(at: TimeOfDay(22, 0), night: night)
    let calendar = now.calendar
    guard let start = night.date(at: .init(1, 30), in: calendar),
      let end = night.date(at: .init(9), in: calendar)
    else { return }
    now.lock = LockStatus(
      .open, span: Span(lock: start, unlock: end), apps: 6, unlocksLeft: 3, version: 0)
    var state = TonightSheets.State()
    _ = TonightSheets.tap(.time("time", .init(3, 0)), on: .lockLaterTime, &state, now)
    let steps = TonightSheets.tap(.tap("save"), on: .lockLaterTime, &state, now)
    for case .send(.lock(.lockLater(let saved))) in steps {
      #expect(Snapshot.clock(saved, calendar) == "3:00 am")
    }
  }
}

extension Snapshot {
  fileprivate static func clock(_ date: Date, _ calendar: Calendar) -> String {
    var copy = Snapshot.standIn()
    copy.calendar = calendar
    return copy.clock(date).plain
  }
}
