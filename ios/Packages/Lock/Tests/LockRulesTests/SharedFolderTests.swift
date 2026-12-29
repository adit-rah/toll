import Foundation
import Testing

@testable import LockDevice
@testable import LockRules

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

  #if canImport(Darwin)
    /// Apple's own way of taking turns, and the wait for one that's stuck ends.
    @Test func aStuckOneIsWaitedForOnlySoLong() async throws {
      let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: place) }
      let gate = Gate()
      defer { gate.open() }
      Thread.detachNewThread { SharedFolder(at: place).alone { gate.pass() } }
      #expect(await gate.isReached())
      let began = ContinuousClock.now
      var times = 0
      SharedFolder(at: place).alone { times += 1 }
      let waited = began.duration(to: .now).seconds
      #expect(times == 1 && waited > LockNumbers.turn - 0.5 && waited < LockNumbers.turn + 2)
      gate.open()
      try await Task.sleep(for: .seconds(0.5))
      // With nobody there it's at once.
      let again = ContinuousClock.now
      SharedFolder(at: place).alone { times += 1 }
      #expect(times == 2 && again.duration(to: .now).seconds < 1)
    }
  #endif

  @Test func thePhonesOwnSecondsOnlyGrow() throws {
    let first = try #require(PhoneClock.ticks())
    let second = try #require(PhoneClock.ticks())
    #expect(first.boot == second.boot && first.seconds <= second.seconds && first.seconds > 0)
  }
}
