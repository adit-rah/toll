import Foundation
import Messages
import PlanEngine
import PlanEngineDevice
import Promises
import StandIns
import Testing

@testable import SavedFiles

/// The parts run in an empty folder, and whatever appears there is on the list. This finds a file by
/// its name on the disk, however the code came by it.
struct RunTests {
  private static func strangers(in root: URL) throws -> [String] {
    try FileManager.default.subpathsOfDirectory(atPath: root.path).filter { path in
      path != Folders.keptName
    }.filter { path in
      let isKept = path.hasPrefix("kept/")
      let name = isKept ? String(path.dropFirst(5)) : path
      return Saved.owner(ofFileNamed: name, in: isKept ? .kept : .shared)?.age != .now
    }.sorted()
  }

  @Test func whateverAppearsIsOnTheList() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "run-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let folders = Folders(shared: root)
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let calendar = People.losesTrack.calendar
    let phone = PretendPhone(folders: folders, disk: PhoneDisk())
    let delete = try #require(DeleteEverything(phone: phone, shared: root))
    #expect(folders.prepare())
    #expect(await delete.goOn(at: now) == nil)

    // Twice, and the second time over files nobody can read, so copies are kept aside.
    let lock = StandInLock(People.losesTrack)
    for turn in 1...2 {
      let plan = Planner(folder: folders.kept, lock: lock, calendar: { calendar })
      _ = await plan.send(.told(question: PlanQuestion.health.rawValue, answers: ["no"]), at: now)
      let messages = try #require(SavedStore<History>(.messages, in: folders.kept))
      #expect(messages.write(History()) == .saved)
      let settings = try #require(SettingsFile(shared: root))
      #expect(settings.keep(SettingsCopy(of: lock, phone: "a")))
      #expect(try Self.strangers(in: root).isEmpty)
      guard turn == 1 else { break }
      for name in ["kept/plan.json", "kept/messages.json", "settings.json"] {
        try Data("half a fi".utf8).write(to: root.appending(path: name))
      }
    }
    let names = try FileManager.default.subpathsOfDirectory(atPath: root.path)
    for saved in [Saved.plan, .messages, .settings, .eraseReady] {
      #expect(names.contains { $0.hasSuffix(saved.file.id) }, "\(saved.id)")
    }
    #expect(names.contains("settings.aside-1.json") && names.contains("kept/messages.aside-1.json"))

    // A name made of pieces is caught here, where reading the code can't.
    try Data().write(to: folders.kept.appending(path: ["di", "ary"].joined()))
    #expect(try Self.strangers(in: root) == ["kept/diary"])

    phone.change { $0.isOnline = false }
    #expect(await delete.start(at: now).left == [.box])
    #expect(
      try FileManager.default.subpathsOfDirectory(atPath: root.path).sorted() == [
        "erasing.json", "kept",
      ])
  }
}
