import Synchronization

/// What `work` gave, or nil once `limit` has passed. It doesn't wait for work that ignores being
/// cancelled, which a question to iPhone may.
package func within<T: Sendable>(
  _ limit: Duration, _ work: @escaping @Sendable () async -> T?
) async -> T? {
  await withCheckedContinuation { (waiting: CheckedContinuation<T?, Never>) in
    let once = Once(waiting)
    let asked = Task { once.resume(await work()) }
    Task {
      try? await Task.sleep(for: limit)
      once.resume(nil)
      asked.cancel()
    }
  }
}

private final class Once<T: Sendable>: Sendable {
  private let waiting: Mutex<CheckedContinuation<T?, Never>?>

  init(_ continuation: CheckedContinuation<T?, Never>) { waiting = Mutex(continuation) }

  func resume(_ value: T?) {
    let one = waiting.withLock { held in
      defer { held = nil }
      return held
    }
    one?.resume(returning: value)
  }
}
