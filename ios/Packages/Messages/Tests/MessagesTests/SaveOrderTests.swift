import Foundation
import Promises
import Synchronization
import Testing

@testable import Messages

struct SaveOrderTests {
  /// A write that takes a while mustn't land on top of a later one.
  @Test func theLastThingWrittenIsTheNewest() async {
    let written = Mutex<[History]>([])
    let messenger = Messenger(
      appName: "Sample", health: { .clear }, calendar: { Calendar(identifier: .gregorian) },
      save: { history in
        if !history.off.contains(.planLines) { Thread.sleep(forTimeInterval: 0.3) }
        written.withLock { $0.append(history) }
      })
    let first = Task.detached { messenger.update { $0.turn(.cards, on: false) } }
    try? await Task.sleep(for: .milliseconds(100))
    let second = Task.detached { messenger.update { $0.turn(.planLines, on: false) } }
    await first.value
    await second.value
    #expect(written.withLock { $0.last } == messenger.history)
  }
}
