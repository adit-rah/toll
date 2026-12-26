import Promises
import Synchronization

/// What the lock would answer, asked once for as long as nothing changes. Asking reads the lock's
/// file, and a page is drawn far more often than that changes.
final class Asked: Sendable {
  private let known = Mutex<[(LockCommand, LockAnswer)]>([])

  func answer(_ command: LockCommand, or ask: () -> LockAnswer) -> LockAnswer {
    if let answer = known.withLock({ $0.first { $0.0 == command }?.1 }) { return answer }
    let answer = ask()
    known.withLock { $0.append((command, answer)) }
    return answer
  }
}
