import Foundation
import Testing

@testable import TollCore

/// Every file the earlier version keeps in the App Group, copies and Toll's leftovers included.
private let oldFiles = [
  "state.json", "state.v2.json", "state.partial-1.json", "state.unreadable-1.json",
  "transitions.jsonl", "nights.jsonl", "windows.json", "model.json", "setup-draft.json",
  "store.jsonl", "ledger-readback.txt", "gate-state.json", "spool.jsonl", "tokens.json",
]

private func contents(_ folder: URL) throws -> [String: Data] {
  var files: [String: Data] = [:]
  for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
    files[name] = try Data(contentsOf: folder.appending(path: name))
  }
  return files
}

private func oldFolder() throws -> URL {
  let folder = FileManager.default.temporaryDirectory.appending(
    path: UUID().uuidString, directoryHint: .isDirectory)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  for name in oldFiles {
    try Data("was \(name)".utf8).write(to: folder.appending(path: name))
  }
  return folder
}

struct EndedLockTests {
  @Test func endingAddsOneFileAndLeavesEveryOldOneAsItWas() throws {
    let folder = try oldFolder()
    let note = folder.appending(path: EndedLock.file)
    let before = try contents(folder)
    var notedWhenLifting = false

    let ended = EndedLock.end(at: note) { notedWhenLifting = EndedLock.isSet(at: note) }

    #expect(ended)
    #expect(notedWhenLifting)
    var after = try contents(folder)
    #expect(after.removeValue(forKey: EndedLock.file) == Data())
    #expect(after == before)
    #expect(!oldFiles.contains(EndedLock.file))
  }

  @Test func aSecondTapChangesNothing() throws {
    let folder = try oldFolder()
    let note = folder.appending(path: EndedLock.file)
    #expect(!EndedLock.isSet(at: note))
    EndedLock.end(at: note) {}
    let once = try contents(folder)
    var lifted = false
    #expect(EndedLock.end(at: note) { lifted = true })
    #expect(lifted)
    #expect(try contents(folder) == once)
  }

  @Test func aNoteThatCannotBeWrittenStillLiftsAndSaysSo() throws {
    let folder = try oldFolder()
    // A file where the folder should be, so nothing can be written under it.
    let note = folder.appending(path: "state.json").appending(path: EndedLock.file)
    var lifted = false
    #expect(!EndedLock.end(at: note) { lifted = true })
    #expect(lifted)
  }
}
