import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

private let noon = Date(timeIntervalSince1970: 1_797_872_400)

@MainActor struct PermissionsTests {
  private let lock = Looks()

  private func host(_ asking: Answers) async -> AppHost {
    var phone = Phone()
    phone.seat = .standIn
    let host = AppHost(
      Starter(PretendStart(phone, standingIn: lock)), phone: asking, keepers: [], sky: .toronto,
      clock: { noon }, calendar: { .current })
    await host.refresh()
    await host.fillIn()
    return host
  }

  @Test func whatWasAnsweredBeforeThisLaunchIsKnownWithoutAsking() async {
    let host = await host(Answers(before: [.screenTime: true, .notifications: false]))
    #expect(host.snapshot().allowed[.screenTime] == true)
    #expect(host.snapshot().allowed[.notifications] == false)
  }

  /// The app asks twice as it opens, and the first is answered last.
  @Test func theLaterAskingIsNewer() async {
    let asking = SlowAnswers()
    let host = AppHost(
      Starter(PretendStart(Phone(), standingIn: lock)), phone: asking, keepers: [], sky: .toronto,
      clock: { noon }, calendar: { .current })
    let first = Task { await host.refresh() }
    await Someone.until { asking.waits.count == 1 }
    let second = Task { await host.refresh() }
    await Someone.until { asking.waits.count == 2 }
    asking.waits.last?.resume(returning: true)
    await Someone.until { host.allowed[.notifications] == true }
    asking.waits.first?.resume(returning: false)
    await first.value
    await second.value
    await host.settled()
    #expect(host.allowed[.notifications] == true)
  }

  @Test func afterAYesToScreenTimeTheLockLooksAgain() async {
    let host = await host(Answers())
    let before = lock.count
    _ = await host.carryOut(.ask(.screenTime))
    #expect(lock.count == before + 1)
  }
}

private struct Answers: AskingPhone {
  var before: [SystemQuestion: Bool] = [:]

  func ask(_ question: SystemQuestion) async -> Bool? { true }
  func already(_ question: SystemQuestion) async -> Bool? { before[question] }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// About notifications, each answered when the test says so.
@MainActor private final class SlowAnswers: AskingPhone {
  var waits: [CheckedContinuation<Bool?, Never>] = []

  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func already(_ question: SystemQuestion) async -> Bool? {
    guard question == .notifications else { return nil }
    return await withCheckedContinuation { waits.append($0) }
  }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

private final class Looks: LockPart {
  private let looks = Mutex(0)
  var count: Int { looks.withLock { $0 } }

  func look(at now: Date) async { looks.withLock { $0 += 1 } }
  func status(at now: Date) -> LockStatus {
    LockStatus(.open, span: nil, apps: 1, unlocksLeft: 3, version: 1)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer { .done(status(at: now)) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}
