import Foundation
import Keeping
import Promises
import Testing

@testable import SavedFiles
@testable import StartDevice

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

struct TroubleDeskTests {
  private func desk(_ folder: URL, _ unsaved: [Unsaved] = [], _ lost: [Lost] = []) -> TroubleDesk {
    TroubleDesk(
      folders: Folders(shared: folder), unsaved: { unsaved }, lost: { lost },
      about: ("1.0.39 (42)", "26.5", "iPhone18,1"))
  }
  private func inFolder(_ use: (URL) async throws -> Void) async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    #expect(Folders(shared: folder).prepare())
    defer { try? FileManager.default.removeItem(at: folder) }
    try await use(folder)
  }
  private func next(_ desk: TroubleDesk, night: Bool = false) -> Snag.What? {
    desk.toTell(at: now, in: calendar, isNight: night)
  }

  @Test func aLostFileIsToldOnceAndNotAgainAfterOpeningTheAppAnew() async throws {
    try await inFolder { folder in
      let lost = [Lost(file: "plan.json", at: now)]
      #expect(desk(folder).snag() == nil)
      let first = desk(folder, [], lost)
      // Not before it's known what they've been told already.
      #expect(next(first) == nil)
      await first.look()
      #expect(next(first) == .lost && next(first, night: true) == nil)
      await first.heard(at: now)
      #expect(next(first) == nil && first.snag()?.events.map(\.what) == [.lost])

      let second = desk(folder, [], lost)
      await second.look()
      #expect(next(second) == nil)
    }
  }

  /// Everything was deleted while it was being saved that they've read the card.
  @Test func afterADeletionNothingIsPutBack() async throws {
    try await inFolder { folder in
      let door = Door()
      let desk = TroubleDesk(
        folders: Folders(shared: folder), unsaved: { [] },
        lost: { [Lost(file: "plan.json", at: now)] },
        about: ("1.0.39 (42)", "26.5", "iPhone18,1"), door: { door })
      await desk.look()
      door.shut()
      await desk.heard(at: now)
      await desk.look()
      let kept = Folders(shared: folder).kept
      let names = try FileManager.default.contentsOfDirectory(atPath: kept.path)
      #expect(names.isEmpty)
      #expect(next(desk) == nil)
    }
  }

  /// What was written into a file never shows, only its name and about how big it is.
  @Test func aReportHasNamesAndSizesAndNothingInside() async throws {
    try await inFolder { folder in
      let kept = Folders(shared: folder).kept
      try Data("Quill at 23:00".utf8).write(to: kept.appending(path: "plan.json"))
      try Data("Quill".utf8).write(to: kept.appending(path: "Quill.json"))
      let desk = desk(
        folder,
        [
          .init(
            file: "plan.json", since: now - 90, last: now, tries: 3, error: "NSPOSIXErrorDomain 28")
        ])
      await desk.look()
      #expect(next(desk) == .notSaved)
      let snag = try #require(desk.snag())
      #expect(snag.files == [.init(name: "plan.json", bytes: 1_000)])
      #expect(!"\(snag)".contains("Quill") && !"\(snag)".contains("23:00"))
    }
  }
}
