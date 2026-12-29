import Foundation
import LockRules
import Synchronization

/// One look's turn at the lock. Whoever is next waits only so long for it (`LockNumbers.turn`) and then
/// goes past, since Screen Time may never have answered. If it answers after all, this look knows an older
/// lock than the one that's there, so it changes nothing more, and the phone is looked at afresh.
final class LockTurn: Sendable {
  private struct State {
    var mark: Data?
    var began = ContinuousClock.now
    var isPassed = false
    var hasWritten = false
  }
  private let state = Mutex(State())

  /// Nil when the mark couldn't be written. Then nothing can tell, and the look goes on: a look that
  /// stops for no reason would leave apps locked.
  func begins(_ mark: Data?) { state.withLock { $0 = State(mark: mark) } }
  func wrote() { state.withLock { $0.hasWritten = true } }
  var hasWritten: Bool { state.withLock { $0.hasWritten } }
  var wasPassed: Bool { state.withLock { $0.isPassed } }

  /// Whether someone went past. The next look puts its own mark in the place of this one's, and takes it
  /// away at its end.
  func isPassed(on disk: any LockDisk) -> Bool {
    state.withLock { state in
      if state.isPassed { return true }
      guard let mark = state.mark, state.began.duration(to: .now).seconds >= LockNumbers.turn else {
        return false
      }
      switch disk.look(at: LockFiles.looking) {
      case .data(let data): state.isPassed = data != mark
      case .nothing: state.isPassed = true
      case .shut: break
      }
      return state.isPassed
    }
  }
}
