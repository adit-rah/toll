import Foundation
import Testing

@testable import Keeping

@Suite struct BreakerNewerWaitingTests {
  /// A newer version left a change waiting, and an older one is opened before it was saved.
  @Test func anOlderVersionLeavesANewerVersionsWaitingCopyAlone() throws {
    let disk = TestDisk()
    disk.set {
      $0.files["/kept/waiting-plan.json"] = Data(#"{"schema":9,"value":{"new":true}}"#.utf8)
    }
    let app = try BreakerApp(disk)
    _ = app.store.read()
    #expect(disk.has("waiting-plan.json"))
  }
}
