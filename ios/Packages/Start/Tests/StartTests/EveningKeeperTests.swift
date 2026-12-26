import Foundation
import Promises
import StandIns
import Start
import StartKeepers
import Testing

/// What's written in the evening outlives the app, and is there the next morning.
@MainActor struct EveningKeeperTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let friday = Night(year: 2026, month: 12, day: 25)

  private func keeper() throws -> EveningKeeper {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return EveningKeeper(PartContext(kept: folder))
  }

  private func at(_ time: TimeOfDay, _ night: Night) -> Snapshot {
    Snapshot.standIn(People.losesTrack, at: time, night: night)
  }

  @Test func aTaskWrittenLateIsThereInTheMorning() async throws {
    let evening = try keeper()
    var shown = at(TimeOfDay(22, 50), friday)
    evening.fill(&shown)
    let command = AppCommand.evening(.saveTask(id: UUID(), text: "Post the form"))
    #expect(await evening.carryOut(command, at: shown.now) == .done)

    var morning = at(TimeOfDay(7), friday)
    try keeper().fill(&morning)
    #expect(morning.tasks.map(\.text) == ["Post the form"])
  }

  @Test func whatIsNotItsOwnIsLeftAlone() async throws {
    let evening = try keeper()
    var shown = at(TimeOfDay(22, 50), friday)
    evening.fill(&shown)
    #expect(await evening.carryOut(.evening(.iWentOutside), at: shown.now) == nil)
  }
}
