import Foundation
import Keeping
import Synchronization

/// What the parts of one start write through. Shut when they're let go.
final class Gate: Sendable {
  /// What they couldn't save yet. It goes with them.
  let waiting: Waiting
  private let open = Mutex(true)

  init(clock: @escaping @Sendable () -> Date = { Date() }) { waiting = Waiting(clock: clock) }

  var isOpen: Bool { open.withLock { $0 } }
  func shut() {
    open.withLock { $0 = false }
    waiting.shut()
  }
}
