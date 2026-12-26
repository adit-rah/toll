import Foundation
import Testing

/// Only run by hand: `OLD=<folder> swift test --filter UpdateTests`.
@MainActor @Suite struct UpdateTests {
  @Test func openedByThisVersion() async throws {
    let environment = ProcessInfo.processInfo.environment
    guard let old = environment["OLD"] else { return }
    let someone = Someone()
    try someone.take(from: URL(fileURLWithPath: old))
    await someone.launch()
    print(someone.describe())
    for time in [(23, 5), (6, 30), (7, 5), (23, 5)] {
      someone.wait(till: time.0, time.1)
      await someone.front()
      await someone.launch()
      print(someone.describe())
    }
  }
}
