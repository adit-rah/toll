import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import Start

/// An iPhone where nothing slow ever comes back: no file is saved, and neither the lock's file nor
/// Screen Time answers. An ordinary tap still shows what it did, and what it shows is what comes true.
@MainActor @Suite(.serialized) struct NothingWaitsTests {
  /// What's slow comes back only when the test says so, and no time goes by for the app either, so a tap
  /// that ends at all waited for nothing, not even for a moment. This only ends one that never would. All
  /// tests share the main thread, and on a busy computer each turn of a tap there takes a second or more.
  private let limit = Duration.seconds(60)

  /// False when the tap had to wait for something slow.
  private func answers(_ input: PageInput, _ someone: Someone) async -> Bool {
    someone.iPhone.setPace(.never)
    let time = HeldLookTests.MadeUpTime()
    let tap = Countdown.$current.withValue(time.countdown) { Task { await someone.act(input) } }
    let isInTime = await soon(tap, within: limit) != nil
    guard isInTime else {
      someone.iPhone.setPace(.atOnce)
      while !time.limits.isEmpty { time.goesBy(.seconds(3600)) }
      await tap.value
      return false
    }
    return true
  }

  private func shown(_ someone: Someone) -> String {
    let words = Journey(Someone.features, at: someone.pageID, someone.host.snapshot())
    return "\(someone.pageID.rawValue)\n\(someone.page?.shown ?? [])\n\(words == nil)"
  }

  /// Someone else who does the same on an iPhone where everything is done at once.
  @Test func allOfSetupTurnsItsPagesByItself() async {
    let slow = Someone()
    let quick = Someone()
    (slow.quiet, quick.quiet) = (.seconds(60), .seconds(60))
    await slow.launch()
    await quick.launch()
    for input in Someone.wholeSetup {
      let name = "\(slow.pageID.rawValue): \(input)"
      if input == .tap("choose"), slow.host.snapshot().allowed[.screenTime] != true {
        // iPhone's own question, and then the lock's first look with the answer.
        slow.iPhone.setPace(.atOnce)
        await slow.act(input)
      } else {
        #expect(await answers(input, slow), "\(name)")
      }
      await quick.act(input)
      #expect(shown(slow) == shown(quick), "\(name)")
    }
    #expect(slow.pageID == quick.pageID)
    slow.iPhone.setPace(.atOnce)
    await slow.host.settled()
    await quick.host.settled()
    #expect(slow.kept == quick.kept)
    #expect(slow.start.lockPart.usual() == quick.start.lockPart.usual())
    #expect(slow.iPhone.state.withLock { $0.timers } == quick.iPhone.state.withLock { $0.timers })
  }

  @Test(arguments: TryTap.ordinary.filter { !$0.asksTheLockItself })
  func anOrdinaryTapWaitsForNothing(_ tap: TryTap) async throws {
    let slow = try await ready(for: tap)
    let quick = try await ready(for: tap)
    let last = try #require(tap.inputs.last)
    #expect(await answers(last, slow))
    await quick.act(last)
    let atOnce = shown(slow)
    #expect(atOnce == shown(quick))
    slow.iPhone.setPace(.atOnce)
    await slow.host.settled()
    await quick.host.settled()
    // What was shown stays so once it's done.
    #expect(shown(slow) == atOnce)
    #expect(slow.kept == quick.kept)
    #expect(slow.start.lockPart.status(at: slow.now) == quick.start.lockPart.status(at: quick.now))
  }

  private func ready(for tap: TryTap) async throws -> Someone {
    let someone = Someone()
    someone.quiet = .seconds(60)
    await someone.setUpAtOnce()
    someone.open(PageID(tap.page))
    for input in tap.inputs.dropLast() { await someone.act(input) }
    try #require(someone.pageID.rawValue == tap.page)
    let last = try #require(tap.inputs.last)
    try #require(someone.controls.contains { $0.id == last.id }, "\(someone.controls)")
    await someone.host.settled()
    return someone
  }
}
