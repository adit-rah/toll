import Foundation
import Testing

@testable import LockDevice

struct SharedFolderTests {
  @Test func filesComeBackAsTheyWere() throws {
    let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: place) }
    let folder = SharedFolder(at: place)
    #expect(folder.look(at: "lock.json") == .nothing && !folder.hasEarlierLock())
    #expect(folder.put(Data("a".utf8), at: "lock.json"))
    #expect(folder.put(Data("b".utf8), at: "lock.json"))
    #expect(folder.look(at: "lock.json") == .data(Data("b".utf8)))
    #expect(try FileManager.default.contentsOfDirectory(atPath: place.path) == ["kept"])
    folder.remove("lock.json")
    #expect(folder.look(at: "lock.json") == .nothing)
    try Data().write(to: place.appending(path: "state.json"))
    #expect(folder.hasEarlierLock())
  }

  /// Something is there and can't be opened. That's never "nothing".
  @Test func whatCantBeOpenedIsntMissing() throws {
    let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: place) }
    try FileManager.default.createDirectory(
      at: place.appending(path: "kept/lock.json"), withIntermediateDirectories: true)
    #expect(SharedFolder(at: place).look(at: "lock.json") == .shut)
    #expect(!SharedFolder(at: place).put(Data(), at: "lock.json"))
  }

  @Test func thePhonesOwnSecondsOnlyGrow() throws {
    let first = try #require(PhoneClock.ticks())
    let second = try #require(PhoneClock.ticks())
    #expect(first.boot == second.boot && first.seconds <= second.seconds && first.seconds > 0)
  }
}
