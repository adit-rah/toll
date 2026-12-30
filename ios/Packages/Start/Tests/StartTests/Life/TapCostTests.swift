import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import Start

/// What one look at the app costs someone with months of nights, counted in what's asked for and not in
/// seconds, which would depend on the computer.
@MainActor @Suite struct TapCostTests {
  static func longTimeUser() async -> Someone {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    for _ in 0..<90 {
      someone.wait(till: 12)
      await someone.front()
    }
    let calendar = someone.iPhone.calendar
    let noon = someone.now
    let nights = (1...90).compactMap { ago -> SleepDay? in
      guard let day = calendar.date(byAdding: .day, value: -ago, to: noon) else { return nil }
      let asleep = day.addingTimeInterval(Double(11 * 3600 + (ago % 7) * 600))
      return SleepDay(
        asleep: asleep, wake: asleep.addingTimeInterval(7.5 * 3600),
        zone: calendar.timeZone.identifier, from: .sleep)
    }
    someone.host.started.plan?.read(nights: nights, at: noon)
    return someone
  }

  /// The lock opens its file each time it's asked anything, and every part asks it the same.
  @Test func oneLookOpensTheLocksFileAFewTimesAtMost() async {
    let someone = await Self.longTimeUser()
    someone.quiet = .seconds(60)
    await someone.launch()
    let before = someone.iPhone.state.withLock { $0.looks }
    _ = someone.host.snapshot()
    // How it stands and the five things it wrote down, each from a file and the mark beside it.
    #expect(someone.iPhone.state.withLock { $0.looks } - before <= 12)
  }

  /// The widget's days are worked out once the taps stop, and at once when the app is left.
  @Test func theWidgetWaitsForTheTapsToStop() async throws {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    let file = someone.iPhone.folder.appendingPathComponent("widget-day.json")
    #expect(FileManager.default.fileExists(atPath: file.path))

    someone.quiet = .seconds(60)
    await someone.launch()
    try FileManager.default.removeItem(at: file)
    await someone.host.carryOut(.send(.plan(.set(.ill, true))))
    #expect(!FileManager.default.fileExists(atPath: file.path))
    await someone.goAway()
    #expect(FileManager.default.fileExists(atPath: file.path))

    someone.quiet = .milliseconds(20)
    await someone.launch()
    try? FileManager.default.removeItem(at: file)
    await someone.host.carryOut(.send(.plan(.set(.ill, false))))
    for _ in 0..<200 where !FileManager.default.fileExists(atPath: file.path) {
      try await Task.sleep(for: .milliseconds(20))
    }
    #expect(FileManager.default.fileExists(atPath: file.path))
  }

  /// Prints what each look takes. `LOOKS` is how many times, for a profiler to have enough to see.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["LOOKS"] != nil)) func profile() async {
    let someone = await Self.longTimeUser()
    someone.quiet = .seconds(60)
    await someone.launch()
    let clock = ContinuousClock()
    let times = Int(ProcessInfo.processInfo.environment["LOOKS"] ?? "") ?? 50
    func measure(_ name: String, _ body: () -> Void) {
      let before = someone.iPhone.state.withLock { $0.looks }
      let took = clock.measure { for _ in 0..<times { body() } }
      let looks = someone.iPhone.state.withLock { $0.looks } - before
      print("COST \(name): \(took / times), lock file read \(looks / times) times")
    }
    let host = someone.host!
    let now = host.snapshot()
    measure("snapshot") { _ = host.snapshot() }
    for tab in [Page.Tab.tonight, .sleep, .friends] {
      someone.show(tab)
      measure("page \(someone.pageID.rawValue)") { _ = someone.journey.page(now) }
    }
    for page in ["settings", "help", "something-changed", "sunday"] {
      someone.open(PageID(page))
      measure("page \(page)") { _ = someone.journey.page(now) }
    }
  }
}
