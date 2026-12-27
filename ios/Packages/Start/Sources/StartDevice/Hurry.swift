import Foundation
import PostOffice
import Start

/// For whoever can't wait as long as the internet may take. Inside `within`, no request goes on past
/// the time there is, and none begins after it: the post office takes that for no answer, writes down
/// what's left to ask, and is done.
enum Hurry {
  @TaskLocal private static var until: ContinuousClock.Instant?

  static func within<T: Sendable>(_ time: Duration, _ work: @Sendable () async -> T) async -> T {
    await $until.withValue(.now + time) { await work() }
  }

  /// Between two tries. Not at all once there's no time for another.
  static func pause(_ seconds: Int) async {
    let wait = Duration.seconds(seconds)
    if let until, .now + wait >= until { return }
    try? await Task.sleep(for: wait)
  }

  struct Late: Error {}

  fileprivate static func post(
    _ ask: @escaping @Sendable () async throws -> Answer
  ) async throws -> Answer {
    guard let until else { return try await ask() }
    guard .now < until else { throw Late() }
    let asking = Task { () -> Result<Answer, any Error> in
      do { return .success(try await ask()) } catch { return .failure(error) }
    }
    // Not a group, which would wait for a request that doesn't stop when it's told to.
    guard let answer = await soon(asking, within: until - .now) else {
      asking.cancel()
      throw Late()
    }
    return try answer.get()
  }
}

struct HurriedWire: Wire {
  let wire: any Wire

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    try await Hurry.post { [wire] in
      try await wire.post(path, body: body, signature: signature)
    }
  }
}
