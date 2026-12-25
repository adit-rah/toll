import Synchronization

/// What the parts of one start write through. Shut when they're let go.
final class Gate: Sendable {
  private let open = Mutex(true)

  var isOpen: Bool { open.withLock { $0 } }
  func shut() { open.withLock { $0 = false } }
}
