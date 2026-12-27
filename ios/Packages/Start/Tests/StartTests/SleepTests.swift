import Foundation
import Promises
import SleepRecord
import Start
import Testing

/// Counts what it's asked. It reads nothing, as a locked phone does.
private final class Asked: SleepReading, @unchecked Sendable {  // Only the main actor calls it.
  private(set) var asks = 0
  private(set) var reads = 0
  var hasMore: Bool?
  func ask() async { asks += 1 }
  func hasMoreToAsk() async -> Bool? { hasMore }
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

  /// An update that reads more than the last one did says so until they've been asked.
  @Test func whatIsLeftToAskIsKnownFromTheStart() async {
    let more = FactKey<Bool>("health.moreToAsk")
    #expect(await opened().snapshot().allowed[.health] == nil)
    sleep.hasMore = false
    #expect(await opened().snapshot().allowed[.health] == true)
    sleep.hasMore = true
    let host = await opened()
    #expect(host.snapshot().facts[more]?.value == true)
    #expect(host.snapshot().allowed[.health] == nil)
    _ = await host.carryOut(.ask(.health))
    #expect(host.snapshot().facts[more] == nil)
  }
}
