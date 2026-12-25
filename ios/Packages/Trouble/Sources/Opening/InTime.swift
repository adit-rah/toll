import Foundation
import Synchronization

/// A note that's waited for a moment and no longer. Once the disk was too slow it's left alone: the
/// guard against a crash may never be what holds the app up.
public final class InTime: NoteKeeping {
  private let note: any NoteKeeping
  private let limit: TimeInterval
  /// One after the other, so the newest is what stays. Blocked, it holds up nobody else's work.
  private let line = DispatchQueue(label: "opening", qos: .userInteractive)
  private let isStuck = Mutex(false)

  public init(_ note: some NoteKeeping, limit: TimeInterval = 0.25) {
    self.note = note
    self.limit = limit
  }

  public func read() -> Data? {
    let found = Found()
    return wait { [note] in found.data.withLock { $0 = note.read() } }
      ? found.data.withLock { $0 } : nil
  }

  public func write(_ data: Data) { _ = wait { [note] in note.write(data) } }

  private func wait(_ work: @escaping @Sendable () -> Void) -> Bool {
    guard !isStuck.withLock({ $0 }) else { return false }
    let done = DispatchSemaphore(value: 0)
    line.async {
      work()
      done.signal()
    }
    guard done.wait(timeout: .now() + limit) == .success else {
      isStuck.withLock { $0 = true }
      return false
    }
    return true
  }

  private final class Found: Sendable { let data = Mutex<Data?>(nil) }
}
