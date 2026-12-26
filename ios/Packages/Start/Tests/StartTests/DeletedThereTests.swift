import Foundation
import Promises
import StandIns
import Start
import StartKeepers
import Testing
import TheDay
import Trials

/// What someone deletes in Settings is gone from the file, and still gone when the app opens again.
@MainActor struct DeletedThereTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  private func context() throws -> PartContext {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return PartContext(kept: folder)
  }

  /// Everything in the folder, also what may have been set aside.
  private func written() throws -> String {
    try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
      .map { try String(contentsOf: $0, encoding: .utf8) }.joined()
  }

  private func evening() -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 0))
    now.situation = []
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    now.facts[.recentSleepStarts] = Fact(
      [SleepStart(now.night.adding(-1, in: now.calendar), TimeOfDay(23, 40))],
      source: .measured(nights: 1), asOf: now.now)
    return now
  }

  @Test func theirTests() async throws {
    var now = evening()
    let keeper = TrialsKeeper(try context())
    keeper.fill(&now)
    let start = TrialCommand.start(Pair(Change(.alcohol), nil))
    _ = await keeper.carryOut(.own(try OwnCommand(TrialCommand.part, start)), at: now.now)
    #expect(try written().contains("alcohol"))
    _ = await keeper.carryOut(
      .own(try OwnCommand(TrialCommand.part, TrialCommand.forget)), at: now.now)
    #expect(try !written().contains("alcohol"))
    let again = TrialsKeeper(try context())
    again.fill(&now)
    #expect(now.own.trials?.all.isEmpty == true)
    #expect(now.facts.value(FactKey<Bool>("test.running"), at: now.now) == false)
    // Deleting isn't answered with an invitation to the next one.
    #expect(now.own.trials?.mayInvite(Around(now)) == false)
  }

  @Test func theirWorkCalendar() async throws {
    var now = evening()
    let keeper = DayKeeper(try context(), phone: nil)
    keeper.fill(&now)
    let pick = DayCommand.pick(.calendar("the-work-one"))
    _ = await keeper.carryOut(.own(try OwnCommand(DayCommand.part, pick)), at: now.now)
    _ = await keeper.carryOut(
      .own(try OwnCommand(DayCommand.part, DayCommand.startTimer)), at: now.now)
    #expect(try written().contains("the-work-one"))
    _ = await keeper.carryOut(.own(try OwnCommand(DayCommand.part, DayCommand.forget)), at: now.now)
    #expect(try !written().contains("the-work-one"))
    DayKeeper(try context(), phone: nil).fill(&now)
    #expect(now.own.day?.kept.picked == nil)
    // The timer that's running still ends when its page says.
    #expect(now.own.day?.kept.timer(at: now.now) != nil)
  }

  @Test func whatTheySaidOfFreeTimeAndTheirTasks() async throws {
    var now = evening()
    let keeper = EveningKeeper(try context())
    keeper.fill(&now)
    #expect(now.facts[.freeTimeWas] == nil)
    let id = UUID()
    for command in [
      EveningCommand.freeTimeWas(wellSpent: true), .saveTask(id: id, text: "Post it"),
    ] {
      _ = await keeper.carryOut(.evening(command), at: now.now)
    }
    keeper.fill(&now)
    #expect(now.facts.value(.freeTimeWas, at: now.now) == [true])
    for command in [EveningCommand.forgetFreeTime, .deleteTask(id)] {
      _ = await keeper.carryOut(.evening(command), at: now.now)
    }
    #expect(try !written().contains("Post it"))
    EveningKeeper(try context()).fill(&now)
    #expect(now.facts[.freeTimeWas] == nil && now.tasks.isEmpty)
    // Deleting an answer doesn't ask for it again the same morning, or turn the question off.
    #expect(now.asksAboutFreeTime == true && now.lastFreeTime == nil)
  }
}
