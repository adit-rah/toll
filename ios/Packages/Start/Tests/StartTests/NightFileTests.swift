import CantSleepPages
import Foundation
import Promises
import SavedFiles
import StartKeepers
import Testing

/// Who someone chose to call, on a real disk.
@MainActor struct NightFileTests {
  private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let person = SomeoneToCall(name: "Robin Example", number: "555-0142")

  private func folders() throws -> Folders {
    let folders = Folders(shared: root)
    try FileManager.default.createDirectory(at: folders.kept, withIntermediateDirectories: true)
    return folders
  }

  private func everything() throws -> String {
    try FileManager.default.subpathsOfDirectory(atPath: root.path).compactMap {
      try? String(contentsOf: root.appending(path: $0), encoding: .utf8)
    }.joined()
  }

  @Test func deletingEverythingTakesIt() throws {
    let folders = try folders()
    defer { try? FileManager.default.removeItem(at: root) }
    NightChoices(kept: folders.kept).keep(callFirst: person)
    #expect(try everything().contains(person.number))
    #expect(folders.erase())
    #expect(try !everything().contains(person.number))
    #expect(NightChoices(kept: folders.kept).value.callFirst == nil)
  }

  @Test func removingSomeoneLeavesNothingOfThem() throws {
    let folders = try folders()
    defer { try? FileManager.default.removeItem(at: root) }
    // A file nobody can read is set aside before it's written over, with whatever it held.
    try Data("{broken \(person.name) \(person.number)".utf8)
      .write(to: folders.kept.appending(path: "night.json"))
    let choices = NightChoices(kept: folders.kept)
    choices.keep(topic: .house)
    choices.keep(callFirst: person)
    choices.keep(callFirst: nil)
    #expect(try !everything().contains(person.name))
    #expect(try !everything().contains(person.number))
    #expect(NightChoices(kept: folders.kept).value.topic == .house)
  }
}
