import Foundation
import Promises
import SleepRecord
import Start
import Testing

private struct Watch: SleepReading {
  let wentOutside: Date?
  func ask() async {}
  func nights(at now: Date) async -> [SleepDay]? { nil }
  func outside(at now: Date) async -> Date? { wentOutside }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private struct Quiet: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

/// A watch that records daylight says they've been outside, as their own tap would.
@MainActor struct DaylightHostTests {
  private let now = Date(timeIntervalSince1970: 1_798_140_000)
  private let key = FactKey<Bool>("outside.today")

  private func opened(_ wentOutside: Date?) async -> Snapshot {
    let now = now
    let host = AppHost(
      Starter(PretendStart()), phone: Quiet(), keepers: [], sky: .toronto,
      clock: { now }, calendar: { .current }, sleep: Watch(wentOutside: wentOutside))
    await host.refresh()
    await host.fillIn()
    return host.snapshot()
  }

  @Test func daylightTodayTicksIt() async {
    #expect(await opened(now.addingTimeInterval(-60)).facts.value(key, at: now) == true)
  }

  @Test func noneLeavesItForTheirTap() async {
    #expect(await opened(nil).facts.value(key, at: now) == nil)
  }
}
