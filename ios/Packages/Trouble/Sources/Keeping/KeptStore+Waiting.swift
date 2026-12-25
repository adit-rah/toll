import Foundation
import SavedFiles

extension KeptStore: Storing { public var triesAgain: Bool { true } }

extension KeptStore: Retried {
  var id: Saved.ID { store.saved.id }

  func tryAgain() {
    use(or: ()) { state in
      state.last.at = .distantPast
      retry(&state)
    }
  }

  func lost() -> Lost? { broken.withLock { $0 } }
  func unsaved() -> Unsaved? { missing.withLock { $0 } }

  /// Doesn't wait for a save that's stuck. What it held can't be reached any more.
  func shut() {
    door.shut()
    missing.withLock { $0 = nil }
    _ = state.withLockIfAvailable { $0 = State() }
  }
}
