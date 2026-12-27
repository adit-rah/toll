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
