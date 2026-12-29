import Foundation
import Promises
import Synchronization

/// Who's told what the lock finds out after it has answered. That's the host whose pages are on the screen.
/// A shortcut, a widget's button and a wake have hosts of their own, and never take its place.
final class LockHears: Sendable {
  struct Who: Sendable {
    /// It said yes, and couldn't do it. When it was tapped comes with it.
    var refused: @Sendable (LockCommand, Date) -> Void
    /// What it last said isn't so any more.
    var changed: @Sendable () -> Void
    /// Everything asked of it is done, one way or another.
    var caughtUp: @Sendable () -> Void
  }
  typealias Clock = @MainActor () -> (now: Date, calendar: Calendar)
  private let who = Mutex<Who?>(nil)
  private let clock = Mutex<Clock?>(nil)

  /// The first host brings it, and the one that's on the screen after that.
  func tellTime(_ new: @escaping Clock, isOnScreen: Bool = false) {
    clock.withLock { if isOnScreen || $0 == nil { $0 = new } }
  }
  func moment() async -> (now: Date, calendar: Calendar)? { await clock.withLock { $0 }?() }

  func tell(_ new: Who) { who.withLock { $0 = new } }
  func refused(_ command: LockCommand, _ at: Date) { who.withLock { $0 }?.refused(command, at) }
  func changed() { who.withLock { $0 }?.changed() }
  func caughtUp() { who.withLock { $0 }?.caughtUp() }
}
