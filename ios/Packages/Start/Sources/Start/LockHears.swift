import Foundation
import Promises
import Synchronization

/// Who's told what the lock finds out after it has answered. That's the host whose pages are on the screen.
/// A shortcut, a widget's button and a wake have hosts of their own, and never take its place.
final class LockHears: Sendable {
  struct Who: Sendable {
    /// It said yes, and couldn't do it. When the command was sent comes with it.
    var refused: @Sendable (LockCommand, Date, LockAnswer.Refusal) -> Void
    /// What it last said isn't so any more.
    var changed: @Sendable () -> Void
    /// Everything asked of it is done, one way or another.
    var caughtUp: @Sendable () -> Void
  }
  private let who = Mutex<Who?>(nil)

  func tell(_ new: Who) { who.withLock { $0 = new } }
  func refused(_ command: LockCommand, sent at: Date, _ why: LockAnswer.Refusal) {
    who.withLock { $0 }?.refused(command, at, why)
  }
  func changed() { who.withLock { $0 }?.changed() }
  func caughtUp() { who.withLock { $0 }?.caughtUp() }
}
