import Foundation
import SavedFiles
import Synchronization

/// A disk where something else happens in the middle of a step.
final class SlyDisk: Disk {
  let inner = TestDisk()
  /// A file that's there and can't be opened.
  let hidden = Mutex<String?>(nil)
  /// Once.
  let beforeThePutEnds = Mutex<(@Sendable () -> Void)?>(nil)
  let whenLookedAt = Mutex<(@Sendable (String) -> Void)?>(nil)

  func look(at url: URL) -> OnDisk {
    whenLookedAt.withLock { $0 }?(url.lastPathComponent)
    let isHidden = hidden.withLock { $0 } == url.lastPathComponent
    return isHidden && inner.has(url.lastPathComponent) ? .shut : inner.look(at: url)
  }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try inner.put(data, at: url, opens: opens, inBackup: inBackup)
    let step = beforeThePutEnds.withLock { step in
      defer { step = nil }
      return step
    }
    step?()
  }
  func move(_ url: URL, over other: URL) throws { try inner.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try inner.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { nil }
  func remove(_ url: URL) throws { try inner.remove(url) }
  func names(in folder: URL) -> [String]? { inner.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool { inner.hold(url, body) }
}
