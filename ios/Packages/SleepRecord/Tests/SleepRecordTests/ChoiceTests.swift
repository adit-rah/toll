import Foundation
import SavedFiles
import Testing

@testable import SleepRecordDevice

struct ChoiceTests {
  private let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString)
  private var file: URL { folder.appendingPathComponent("zones.json") }

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  private func look(choosing: Bool = false) -> Bool {
    ZoneFile.saw(
      toronto, at: at(10, 12), in: folder, choosing: choosing, files: PlainFiles()) != nil
  }

  @Test func nothingIsReadOrKeptBeforeSomeoneChooses() {
    #expect(!look())
    #expect(!FileManager.default.fileExists(atPath: file.path))
    #expect(look(choosing: true))
    #expect(look())
  }

  @Test func deletingEverythingTakesTheChoiceAndNothingWritesItBack() throws {
    #expect(look(choosing: true))
    try FileManager.default.removeItem(at: file)
    #expect(!look())
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  @Test func aDamagedFileIsStillAChoice() throws {
    try Data("not this".utf8).write(to: file)
    #expect(look())
    #expect(look())
  }
}
