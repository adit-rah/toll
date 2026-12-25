import Foundation
import Messages
import PlanEngine
import PlanEngineDevice
import Promises
import StandIns
import Testing

@testable import SavedFiles

/// Two people who differ only in what they said and showed about their health leave the same backup.
struct HealthTests {
  struct Left {
    var inBackup: [String: Data] = [:]
    var kept: [String: Data] = [:]
  }

  private func live(answers: [String], sleep: Double, isIll: Bool) async throws -> Left {
    let root = FileManager.default.temporaryDirectory.appending(path: "health-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let folders = Folders(shared: root)
    #expect(folders.prepare())

    // The real writers, one after another.
    let lock = StandInLock(People.losesTrack)
    let calendar = People.losesTrack.calendar
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let plan = Planner(folder: folders.kept, lock: lock, calendar: { calendar })
    _ = await plan.send(.told(question: PlanQuestion.health.rawValue, answers: answers), at: now)
    plan.read(
      nights: (1...20).map { day in
        let asleep = now - Double(day) * 86_400
        return SleepDay(asleep: asleep, wake: asleep + sleep * 3600, zone: "UTC")
      }, at: now)
    if isIll { _ = await lock.send(.pause(.ill, until: now + 86_400), at: now) }
    let settings = try #require(SettingsFile(shared: folders.shared))
    #expect(settings.keep(SettingsCopy(of: lock, phone: "a")))
    let setup = try #require(AnswersFile<[String]>(.setup, kept: folders.kept))
    let health = try #require(AnswersFile<[String]>(.health, kept: folders.kept))
    #expect(setup.keep(answers) && health.keep(answers))
    let messages = try #require(SavedStore<History>(.messages, in: folders.kept))
    #expect(messages.write(History()) == .saved)
    #expect(Sweep().strangers(in: folders.shared, .shared).isEmpty)
    #expect(Sweep().strangers(in: folders.kept, .kept).isEmpty)

    var left = Left()
    for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
      guard let data = try? Data(contentsOf: root.appending(path: path)) else { continue }
      // Everything goes in a backup unless it's in the folder that's kept out.
      if path.hasPrefix("kept/") { left.kept[path] = data } else { left.inBackup[path] = data }
    }
    return left
  }

  @Test func noAnswerAboutHealthReachesABackup() async throws {
    let well = try await live(answers: ["no"], sleep: 8, isIll: false)
    let ill = try await live(answers: ["apnea"], sleep: 5, isIll: true)
    #expect(well.inBackup.keys.sorted() == ["settings.json"])
    #expect(well.inBackup == ill.inBackup)
    // They did differ, and that's in the files that stay here.
    for name in ["kept/plan.json", "kept/setup.json", "kept/health.json"] {
      #expect(well.kept[name] != ill.kept[name], "\(name)")
    }
  }

  /// Whatever is in a backup or travels is on the list as holding nothing about health.
  @Test func theListSaysTheSame() {
    for saved in Saved.all where saved.isInBackup || !saved.place.isFile {
      #expect(!saved.file.aboutHealth, "\(saved.id)")
    }
    #expect(Saved.plan.place == .kept && Saved.lockBook.place == .kept)
  }
}
