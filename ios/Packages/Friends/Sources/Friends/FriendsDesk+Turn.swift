import Synchronization

/// What's told to the post office happens one after another, in the order it was asked, so two never
/// tell the same thing.
extension FriendsDesk {
  func inTurn<Value: Sendable>(_ work: @escaping @Sendable () async -> Value) async -> Value {
    await queue(work).value
  }

  /// For what's already in the list and only has to be told. A page goes on after a moment, and the
  /// telling goes on without it: a server that says nothing never holds a page.
  func tellInTurn(_ work: @escaping @Sendable () async -> Void) async {
    await patiently(queue(work))
  }

  /// Comes back when the work is done, or after a moment, and the work goes on without the page.
  func patiently(_ telling: Task<Void, Never>) async {
    guard let patience else { return await telling.value }
    await withCheckedContinuation { waiting in
      let once = Once(waiting)
      let timer = Task {
        try? await Task.sleep(for: patience)
        once.resume()
      }
      Task {
        await telling.value
        once.resume()
        timer.cancel()
      }
    }
  }

  private func queue<Value: Sendable>(
    _ work: @escaping @Sendable () async -> Value
  ) -> Task<Value, Never> {
    last.withLock { last in
      let before = last
      let task = Task {
        await before?.value
        return await work()
      }
      last = Task { _ = await task.value }
      return task
    }
  }
}

private final class Once: Sendable {
  private let waiting: Mutex<CheckedContinuation<Void, Never>?>
  init(_ waiting: CheckedContinuation<Void, Never>) { self.waiting = Mutex(waiting) }

  func resume() {
    let one = waiting.withLock { held in
      defer { held = nil }
      return held
    }
    one?.resume()
  }
}
