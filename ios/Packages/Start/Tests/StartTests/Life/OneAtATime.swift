import Synchronization
import Testing

/// For suites that open apps without the lock. The program counts how often it did in one place, for the
/// one iPhone it's on. Here there are many at once, and another suite's way out would make this one's lock
/// unsure of its own iPhone.
struct OneAtATime: SuiteTrait, TestScoping {
  private struct Line {
    var isTaken = false
    var waiting: [CheckedContinuation<Void, Never>] = []
  }
  private static let line = Mutex(Line())

  func provideScope(
    for test: Test, testCase: Test.Case?, performing work: @Sendable () async throws -> Void
  ) async throws {
    await withCheckedContinuation { one in
      let isFree = Self.line.withLock { line in
        if line.isTaken { line.waiting.append(one) }
        defer { line.isTaken = true }
        return !line.isTaken
      }
      if isFree { one.resume() }
    }
    defer {
      let next = Self.line.withLock { line in
        line.isTaken = !line.waiting.isEmpty
        return line.waiting.isEmpty ? nil : line.waiting.removeFirst()
      }
      next?.resume()
    }
    try await work()
  }
}

extension Trait where Self == OneAtATime {
  static var oneAtATime: Self { Self() }
}
