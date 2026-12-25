import Foundation
import Testing

@testable import Lock

/// #218: the block screen read no block while a Study block was on. The block screen can't wait on
/// a writer or write, and where its coordinated read is refused it must still read the file, which
/// every writer replaces whole.
struct ShieldReadTests {
  @Test func aFileThatsThereButCantBeOpenedIsStillUnreadable() throws {
    var store = LockStore(
      url: FileManager.default.temporaryDirectory.appending(
        path: "shield-\(UUID().uuidString)", directoryHint: .isDirectory))
    // A folder where the file should be: there, but no data comes out of it.
    try FileManager.default.createDirectory(at: store.url, withIntermediateDirectories: true)
    store.coordinatedRead = { _ in .unreadable }
    #expect(store.loadIfReadable() == nil)
  }
}
