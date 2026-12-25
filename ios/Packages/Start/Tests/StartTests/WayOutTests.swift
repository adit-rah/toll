import CantSleepPages
import Foundation
import Promises
import StageRules
import Synchronization
import Testing

@testable import Start

/// The phone, remembering who was called.
private final class Calls: AskingPhone {
  private let numbers = Mutex([String]())
  var made: [String] { numbers.withLock { $0 } }
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool {
    numbers.withLock { $0.append(number) }
    return true
  }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

private struct TroubledLock: LockPart {
  enum Trouble: CaseIterable { case stuck, refuses, unreadable }
  let trouble: Trouble

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.notSetUp, status(at: now))
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if trouble == .stuck { try? await Task.sleep(for: .seconds(60)) }
    return .refused(.notSetUp, status(at: now))
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.readOnly, status(at: now))
  }
  func status(at now: Date) -> LockStatus {
    LockStatus(.broken(.filesUnusable), span: nil, apps: 0, unlocksLeft: nil, version: 0)
  }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

/// The help page's own steps, carried out as the stage does it, on the app's own parts.
@MainActor struct WayOutTests {
  @Test(arguments: TroubledLock.Trouble.allCases + [nil])
  fileprivate func theCallGoesAheadWhateverTheLockDoes(_ trouble: TroubledLock.Trouble?) async {
    var phone = Phone()
    phone.seat = trouble == nil ? .none : .standIn
    var toronto = Calendar(identifier: .gregorian)
    toronto.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let calendar = toronto
    let calls = Calls()
    let host = AppHost(
      Starter(PretendStart(phone, standingIn: trouble.map { TroubledLock(trouble: $0) })),
      phone: calls, keepers: [], sky: .toronto, clock: { .distantPast }, calendar: { calendar })
    await host.refresh()
    var state = CantSleepFlow.start(.help, host.snapshot())
    let steps = CantSleepFlow.tap(.tap("emergency"), on: .help, &state, host.snapshot())
    // Apps are asked open first.
    #expect(steps.first == .send(.lock(.unlock(.urgent))))
    let began = ContinuousClock.now
    for index in steps.indices {
      _ = await WaysOut.carryOut(steps, at: index) { await host.carryOut($0) }
    }
    #expect(calls.made == ["911"])
    #expect(ContinuousClock.now - began < .seconds(10))
  }
}
