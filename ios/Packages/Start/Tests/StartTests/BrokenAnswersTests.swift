import Foundation
import HealthPages
import Promises
import SavedFiles
import SetupPages
import StandIns
import StartKeepers
import Testing

/// Setup's and health's answers when their files are there and can't be read, on a real disk.
@MainActor struct BrokenAnswersTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let broken = Data("{broken".utf8)

  private func broke(_ name: String) throws -> URL {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appending(path: name)
    try broken.write(to: url)
    return url
  }

  private func opening(_ own: OwnState, usual: UsualHours?) -> [PageID] {
    Setup.unfinished(
      Snapshot(
        now: Date(timeIntervalSince1970: 1_798_218_000), calendar: .current,
        lock: LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 1),
        usual: usual, sky: .toronto, own: own))
  }

  @Test func setupWithLockTimesStaysDone() throws {
    let url = try broke("setup.json")
    defer { try? FileManager.default.removeItem(at: folder) }
    var own = OwnState()
    SetupKeeper(kept: folder).write(into: &own)
    let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))
    #expect(opening(own, usual: hours) == [])
    #expect(opening(own, usual: nil) == [.setup])
    #expect(try Data(contentsOf: url) == broken)
  }

  @Test func healthIsNeverTakenForNotAsked() throws {
    let url = try broke("health.json")
    defer { try? FileManager.default.removeItem(at: folder) }
    let keeper = HealthKeeper(kept: folder)
    var own = OwnState()
    keeper.write(into: &own)
    #expect(own[.health] == .unread)
    #expect(try Data(contentsOf: url) == broken)
  }

  @Test func anAnswerGivenSetsTheBrokenFileAsideFirst() throws {
    _ = try broke("health.json")
    defer { try? FileManager.default.removeItem(at: folder) }
    let keeper = HealthKeeper(kept: folder)
    keeper.carryOut(try OwnCommand("health", HealthKept()))
    var own = OwnState()
    keeper.write(into: &own)
    #expect(own[.health] == HealthKept())
    let held = try FileManager.default.contentsOfDirectory(atPath: folder.path).compactMap {
      try? Data(contentsOf: folder.appending(path: $0))
    }
    #expect(held.contains(broken))
    #expect(held.count == 2)
  }

  @Test func theQuestionAboutTheirNightsIsPutUpOnceAnsweredOrNot() {
    let keeper = HealthKeeper(kept: nil)
    var now = Snapshot.standIn(People.insomnia)
    now.nights = (0..<14).map { ago in
      NightRecord(
        night: now.night.adding(ago - 14, in: now.calendar), planned: nil, start: .onTime,
        end: .onTime, version: 1)
    }
    #expect(keeper.due(in: now) == PageID("health-signs"))
    keeper.write(into: &now.own)
    #expect(keeper.due(in: now) == nil)
  }
}
