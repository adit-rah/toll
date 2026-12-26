import Foundation
import Testing

@testable import Keeping

@Suite struct BreakerPartFileTests {
  /// One broken entry in the file, and the phone locks before the change is saved.
  @Test func aChangeOverAPartlyBrokenFileIsStillKeptOnTheDisk() throws {
    let disk = TestDisk()
    disk.set {
      $0.files["/kept/plan.json"] = Data(#"{"schema":1,"value":{"a":1,"b":"x"}}"#.utf8)
    }
    let app = try BreakerApp(disk)
    #expect(app.store.read().value == ["a": 1])
    disk.set { $0.isLocked = true }
    #expect(app.store.write(["a": 2]) == .notNow)
    #expect(disk.has("waiting-plan.json"))

    disk.set { $0.isLocked = false }
    let next = try BreakerApp(disk)
    #expect(next.store.read().value == ["a": 2])
  }
}
