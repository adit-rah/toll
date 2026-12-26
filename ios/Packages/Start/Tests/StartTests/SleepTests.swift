import Foundation
import Promises
import SleepRecord
import Start
import Testing

/// Counts what it's asked. It reads nothing, as a locked phone does.
private final class Asked: SleepReading, @unchecked Sendable {  // Only the main actor calls it.
  private(set) var asks = 0
  private(set) var reads = 0
  func ask() async { asks += 1 }
  func nights(at now: Date) async -> [SleepDay]? {
    reads += 1
    return nil
  }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private struct Quiet: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

@MainActor struct SleepTests {
  private let sleep = Asked()

  private func opened() async -> AppHost {
    let host = AppHost(
      Starter(PretendStart()), phone: Quiet(), keepers: [], sky: .toronto,
      clock: { Date(timeIntervalSince1970: 1_798_140_000) }, calendar: { .current }, sleep: sleep)
    await host.refresh()
    await host.fillIn()
    return host
  }

  @Test func openingReadsAndAsksNothing() async {
    _ = await opened()
    #expect(sleep.reads == 1)
    #expect(sleep.asks == 0)
  }

  @Test func choosingItAsksThenReads() async {
    let host = await opened()
    #expect(await host.carryOut(.ask(.health)) == .answered(.health, true))
    #expect(sleep.asks == 1)
    #expect(sleep.reads == 2)
  }
}
