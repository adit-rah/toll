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
    /// The lock's own book, for how it will be at another moment. iPhone was asked for the first one.
    var mind: (any LockInMind)?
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
    let (known, mind) = look.known.withLock { ($0.statuses[now], $0.mind) }
    if let known { return known }
    if let mind { return mind.status(at: now) }
    let status = lock.status(at: now)
    let book = (lock as? LockAhead)?.inMind(at: now, is: status)
    look.known.withLock {
      $0.statuses[now] = status
      $0.mind = book
    }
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
