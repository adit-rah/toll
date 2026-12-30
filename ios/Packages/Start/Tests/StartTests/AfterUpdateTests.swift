import Foundation
import Promises
import StageRules
import Testing

@testable import Start

/// iPhone just after a restart: it says what they've answered only once the test lets it.
private struct Slow: AskingPhone {
  let answers = Gate()
  func ask(_ question: SystemQuestion) async -> Bool? {
    await answers.wait()
    return nil
  }
  func already(_ question: SystemQuestion) async -> Bool? {
    await answers.wait()
    return true
  }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// An iPhone that v0.4.0 set up, opened by this version while iPhone is slow to answer.
@MainActor @Suite(.serialized) struct AfterUpdateTests {
  /// How long until the page is told, with nothing answered.
  private func told(_ iPhone: SimPhone) async -> Duration {
    var made = Phone()
    (made.isEarlier, made.earlier) = (false, .nothing)
    let slow = Slow()
    let host = AppHost(
      Starter(SimStart(iPhone, rest: PretendStart(made))), phone: slow, keepers: [], sky: .toronto,
      clock: { iPhone.state.withLock { $0.clock } ?? Date(timeIntervalSince1970: 1_798_140_000) },
      calendar: { iPhone.calendar })
    let began = ContinuousClock.now
    var told: Duration?
    host.changed = { if told == nil, host.isKnown { told = ContinuousClock.now - began } }
    await host.refresh()
    slow.answers.open()
    await host.settled()
    return told ?? (ContinuousClock.now - began)
  }

  /// v0.4.0 didn't keep what iPhone had said, so the first opening after it waits for iPhone, once.
  /// An older plan file costs nothing by itself.
  @Test func onlyWhatIPhoneSaidIsWaitedForAndOnlyOnce() async throws {
    let iPhone = try SimPhone.owner("v40-b")
    let plan = iPhone.folder.appendingPathComponent("plan.json")
    let old = try Data(contentsOf: plan)
    let first = await told(iPhone)
    try old.write(to: plan)
    let later = await told(iPhone)
    #expect(first >= .seconds(3))
    #expect(later < .seconds(2))
  }
}
