import Foundation
import Synchronization

/// What `work` gives, or nil once it has had `seconds`. The work goes on, and what it gives then is
/// dropped. It has a thread of its own: something stuck must not take one that others wait for. And it
/// goes on where it was called, so for a page that's never one of the few that may all be stuck.
package func atMost<T: Sendable>(
  _ seconds: TimeInterval, isolation: isolated (any Actor)? = #isolation,
  _ work: @escaping @Sendable () -> T
) async -> T? {
  await first(within: seconds) { answer in
    let thread = Thread { answer(work()) }
    thread.qualityOfService = .userInitiated
    thread.start()
  }
}

package func atMost<T: Sendable>(
  _ seconds: TimeInterval, isolation: isolated (any Actor)? = #isolation,
  waiting work: @escaping @Sendable () async -> T
) async -> T? {
  await first(within: seconds) { answer in
    Task.detached(priority: .userInitiated) { answer(await work()) }
  }
}

private func first<T: Sendable>(
  within seconds: TimeInterval, isolation: isolated (any Actor)? = #isolation,
  _ begin: (@escaping @Sendable (T?) -> Void) -> Void
) async -> T? {
  await withCheckedContinuation { (waiting: CheckedContinuation<T?, Never>) in
    let once = Once(waiting)
    // Not a sleeping task: that wakes on the threads that may all be stuck.
    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + seconds) {
      once.resume(nil)
    }
    begin { once.resume($0) }
  }
}

private final class Once<T: Sendable>: Sendable {
  private let waiting: Mutex<CheckedContinuation<T?, Never>?>
  init(_ waiting: CheckedContinuation<T?, Never>) { self.waiting = Mutex(waiting) }

  func resume(_ value: T?) {
    let one = waiting.withLock { held in
      defer { held = nil }
      return held
    }
    one?.resume(returning: value)
  }
}
