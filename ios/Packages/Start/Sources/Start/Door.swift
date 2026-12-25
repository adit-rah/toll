import Synchronization

/// What the screens' parts are behind. Once it's shut nothing gets in, and whoever shut it waits for
/// what's already inside.
final class Door: Sendable {
  private let state = Mutex((isShut: false, inside: 0))

  var isShut: Bool { state.withLock { $0.isShut } }

  /// False once shut. Each true is followed by one `leave`.
  func enter() -> Bool {
    state.withLock {
      guard !$0.isShut else { return false }
      $0.inside += 1
      return true
    }
  }

  func leave() { state.withLock { $0.inside -= 1 } }

  /// Waits `patience` at most: something that hangs must not stop a deletion.
  func shut(waiting patience: Duration) async {
    state.withLock { $0.isShut = true }
    let step = Duration.milliseconds(10)
    var waited = Duration.zero
    while state.withLock({ $0.inside > 0 }), waited < patience {
      try? await Task.sleep(for: step)
      waited += step
    }
  }
}
