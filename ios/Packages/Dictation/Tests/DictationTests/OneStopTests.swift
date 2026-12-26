import Testing

@testable import Dictation

@MainActor struct OneStopTests {
  @Test func twoStopsAtOnceShareOneAnswer() async {
    let once = OneStop()
    let recognizer = Recognizer()
    let first = Task { await once.stop { await recognizer.finish() } }
    let second = Task { await once.stop { await recognizer.finish() } }
    while recognizer.waiting == nil { await Task.yield() }
    for _ in 0..<20 { await Task.yield() }
    recognizer.say("milk")
    #expect(await first.value == "milk")
    #expect(await second.value == "milk")
    #expect(recognizer.asked == 1)
  }
}

/// Answers when told to, and keeps only the last to wait, as iPhone's does here.
@MainActor private final class Recognizer {
  private(set) var asked = 0
  private(set) var waiting: CheckedContinuation<String, Never>?

  func finish() async -> String {
    asked += 1
    return await withCheckedContinuation { waiting = $0 }
  }

  func say(_ words: String) {
    waiting?.resume(returning: words)
    waiting = nil
  }
}
