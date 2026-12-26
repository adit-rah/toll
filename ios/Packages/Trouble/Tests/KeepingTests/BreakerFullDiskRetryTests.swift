import Testing

@testable import Keeping

@Suite struct BreakerFullDiskRetryTests {
  /// The copy beside the file was safely written. A later try on a fuller disk must not take it away.
  @Test func aRetryOnAFullDiskKeepsTheCopyThatWasAlreadySafe() throws {
    let disk = TestDisk()
    let app = try BreakerApp(disk)
    #expect(app.store.write(["a": 1]) == .saved)
    disk.set { $0.isLocked = true }
    #expect(app.store.write(["a": 2]) == .notNow)
    #expect(disk.has("waiting-plan.json"))

    disk.set {
      $0.isLocked = false
      $0.isFull = true
    }
    app.waiting.tryAgain()
    #expect(disk.has("waiting-plan.json"))

    // Closed, and opened again with room.
    disk.set { $0.isFull = false }
    let next = try BreakerApp(disk)
    #expect(next.store.read().value == ["a": 2])
  }
}
