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

extension KeptStore {
  /// Whether the file is as it was when this couldn't be saved.
  func isStillDue(_ held: State.Held) -> Bool {
    let there: Value?
    switch store.read() {
    case .value(let value), .part(let value, _): there = value
    case .nothing: there = nil
    // Nobody can tell now, or the store keeps aside what nobody can read.
    case .shut, .newer, .unreadable: return true
    }
    // It could be read again, or it's gone: someone has been at it since.
    if case .broken = held.was { return false }
    return there != held.now && join.joined(held.was.value ?? there, held.now, there) != nil
  }
}
