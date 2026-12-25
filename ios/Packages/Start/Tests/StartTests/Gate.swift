import Synchronization

/// Holds whoever waits until the test says the word, however slow or quick the machine is.
final class Gate: Sendable, Equatable {
  static func == (one: Gate, other: Gate) -> Bool { one === other }

  private let held = Mutex((isOpen: false, waiting: [CheckedContinuation<Void, Never>]()))

  func wait() async {
    await withCheckedContinuation { waiting in
      let isOpen = held.withLock {
        if !$0.isOpen { $0.waiting.append(waiting) }
        return $0.isOpen
      }
      if isOpen { waiting.resume() }
    }
  }

  /// For good: whoever comes later goes straight through.
  func open() {
    let waiting = held.withLock { kept in
      let waiting = kept.waiting
      kept = (true, [])
      return waiting
    }
    for one in waiting { one.resume() }
  }
}
