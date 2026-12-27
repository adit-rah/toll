import Foundation
import Promises
import Synchronization

/// Every part asks the lock the same things while one picture of the app is put together, and the lock
/// opens its file for each. Inside `during` the first answer serves them all. It's let go when that
/// ends: other programs change the lock's file too, so nothing here outlasts one look.
final class OneLook: Sendable {
  @TaskLocal private static var current: OneLook?

  private struct Known {
    var statuses: [Date: LockStatus] = [:]
    var notes: LockNotes?
    /// Work that was started inside a look and goes on after it still has it, and mustn't use it.
    var isOver = false
  }
  private let known = Mutex(Known())

  static func during<T>(_ look: () -> T) -> T {
    guard under == nil else { return look() }
    let this = OneLook()
    defer { this.known.withLock { $0 = Known(isOver: true) } }
    return $current.withValue(this) { look() }
  }

  private static var under: OneLook? {
    current.flatMap { look in look.known.withLock { $0.isOver } ? nil : look }
  }

  static func status(of lock: any LockPart, at now: Date) -> LockStatus {
    guard let look = under else { return lock.status(at: now) }
    if let status = look.known.withLock({ $0.statuses[now] }) { return status }
    let status = lock.status(at: now)
    look.known.withLock { $0.statuses[now] = status }
    return status
  }

  /// Nil when no look is under way.
  static func notes(of lock: any LockPart) -> LockNotes? {
    guard let look = under else { return nil }
    if let notes = look.known.withLock({ $0.notes }) { return notes }
    let notes = lock.notes()
    look.known.withLock { $0.notes = notes }
    return notes
  }
}
