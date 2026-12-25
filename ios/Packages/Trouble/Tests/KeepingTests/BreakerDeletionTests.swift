import Foundation
import SavedFiles
import Synchronization
import Testing

@testable import Keeping

/// The first write hangs until it's let go, and then fails.
private final class HangingDisk: Disk {
  let inner = TestDisk()
  let entered = DispatchSemaphore(value: 0)
  let go = DispatchSemaphore(value: 0)
  private let isFirst = Mutex(true)

  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    let hangs = isFirst.withLock { first in
      defer { first = false }
      return first
    }
    if hangs {
      entered.signal()
      go.wait()
      throw TestDisk.Failed()
    }
    try inner.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func look(at url: URL) -> OnDisk { inner.look(at: url) }
  func move(_ url: URL, over other: URL) throws { try inner.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try inner.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { nil }
  func remove(_ url: URL) throws { try inner.remove(url) }
  func names(in folder: URL) -> [String]? { inner.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool { inner.hold(url, body) }
}

@Suite struct BreakerDeletionTests {
  /// A second save is waiting its turn behind a stuck one when "Delete everything" shuts the store.
  @Test func aSaveStillInLineIsNotWrittenAfterEverythingWasDeleted() throws {
    let disk = HangingDisk()
    let app = try BreakerApp(disk)
    let done = DispatchGroup()
    let save: @Sendable (Int) -> Void = { value in
      done.enter()
      Thread {
        app.store.write(["a": value])
        done.leave()
      }.start()
    }
    save(1)
    disk.entered.wait()
    save(2)
    Thread.sleep(forTimeInterval: 0.3)
    app.waiting.shut()
    // Erased.
    disk.inner.set { $0.files = [:] }
    disk.go.signal()
    done.wait()
    #expect(!disk.inner.has("plan.json"))
  }
}
