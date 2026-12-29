import Foundation
import Promises
import Synchronization

/// The commands of one tap, on their way. The next tap's go after them, and setup's answers and the plan
/// aren't written while they're still being asked. Neither lasts past the moment this one has to wait for
/// something slow: a lock that doesn't answer mustn't hold what only needs the disk.
final class Tap: Sendable {
  @TaskLocal static var current: Tap?

  private struct State {
    var isPassed = false
    var waiting: [CheckedContinuation<Void, Never>] = []
    var whenPassed: (@Sendable () -> Void)?
    /// What this tap still has to ask of the lock, after the command it's at.
    var rest: [LockCommand] = []
    var whenOver: [@Sendable () -> Void] = []
  }
  private let state = Mutex(State())

  /// Longer than any tap takes that waits for nothing.
  private static let longest = 0.5

  init(whenPassed: @escaping @Sendable () -> Void) {
    state.withLock { $0.whenPassed = whenPassed }
  }

  /// Its turn has come.
  func begin() {
    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + Self.longest) {
      [weak self] in self?.pass()
    }
  }

  /// Whatever comes after this tap needn't wait for it any more.
  func pass() {
    let (waiting, passed) = state.withLock { state in
      defer { (state.isPassed, state.waiting, state.whenPassed) = (true, [], nil) }
      return (state.waiting, state.whenPassed)
    }
    passed?()
    for one in waiting { one.resume() }
  }

  /// Every command has its answer.
  func over() {
    pass()
    let last = state.withLock { state in
      defer { (state.rest, state.whenOver) = ([], []) }
      return state.whenOver
    }
    for one in last { one() }
  }
  func whenOver(_ last: @escaping @Sendable () -> Void) {
    state.withLock { $0.whenOver.append(last) }
  }

  var rest: [LockCommand] {
    get { state.withLock { $0.rest } }
    set { state.withLock { $0.rest = newValue } }
  }

  func passed() async {
    await withCheckedContinuation { waiting in
      let isPassed = state.withLock { state in
        if !state.isPassed { state.waiting.append(waiting) }
        return state.isPassed
      }
      if isPassed { waiting.resume() }
    }
  }
}
