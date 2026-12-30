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

  /// Looks tell by the stamp whether another program has written the book since. It may have written the very
  /// same one again, and stopped a timer by it.
  @Test func theSameBookWrittenAgainHasAnotherStamp() {
    let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: place) }
    let folder = SharedFolder(at: place)
    #expect(folder.stamp(of: "lock.json") == .none)
    // As fast as it goes, in the same place and with the same size. Numbers of files come back, their times
    // don't.
    var seen: [Stamp] = []
    for index in 0..<3000 {
      if index % 7 == 6 { folder.remove("lock.json") }
      #expect(folder.put(Data("a".utf8), at: "lock.json"))
      seen.append(folder.stamp(of: "lock.json"))
    }
    #expect(seen.last == folder.stamp(of: "lock.json"))
    #expect(Set(seen.map { "\($0)" }).count == seen.count)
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
