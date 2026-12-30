import Foundation
import Pages
import Promises
import StandIns
import Synchronization
import Testing

@testable import Start

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

/// A lock that says no to everything, until it's told its state changed.
private final class NoLock: LockPart {
  let locked = Mutex(false)

  func status(at now: Date) -> LockStatus {
    let state: LockState = locked.withLock { $0 } ? .due : .open
    return LockStatus(state, span: nil, apps: 1, unlocksLeft: nil, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.tooEarly, status(at: now))
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    .refused(.tooEarly, status(at: now))
  }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

private struct SaysYes: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? {
    question == .notifications ? true : nil
  }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

/// An iPad, or an iPhone that won't.
private struct CallsNobody: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

@MainActor private final class Clock {
  var now = Date(timeIntervalSince1970: 1_798_140_000)
}

@MainActor struct AppHostTests {
  private let clock = Clock()
  private let refused = FactKey<LockAnswer.Refusal>("lock.refused")

  private func host(_ pretend: PretendStart) async -> AppHost {
    let clock = clock
    let host = AppHost(
      Starter(pretend), phone: SaysYes(), keepers: [], sky: .toronto, clock: { clock.now },
      calendar: { calendar })
    await host.refresh()
    return host
  }

  private func refusing() async -> (AppHost, NoLock) {
    let lock = NoLock()
    var phone = Phone()
    phone.seat = .standIn
    return (await host(PretendStart(phone, standingIn: lock)), lock)
  }

  @Test func theLocksNoStaysForAMinute() async {
    let (host, _) = await refusing()
    _ = await host.carryOut(.send(.lock(.lockNow(from: .app))))
    let facts = host.snapshot().facts
    #expect(facts.value(refused, at: clock.now) == .tooEarly)
    clock.now += RefusalSaid.lasts
    #expect(host.snapshot().facts[refused] == nil)
  }

  @Test func itGoesAsSoonAsTheLockChanges() async {
    let (host, lock) = await refusing()
    _ = await host.carryOut(.send(.lock(.lockNow(from: .app))))
    lock.locked.withLock { $0 = true }
    #expect(host.snapshot().facts[refused] == nil)
    lock.locked.withLock { $0 = false }
    #expect(host.snapshot().facts[refused] == nil)
  }

  @Test func deletingGoesToTheStartWhichLetsGoFirst() async {
    let pretend = PretendStart()
    let host = await host(pretend)
    _ = await host.carryOut(.send(.lock(.deleteEverything)))
    let asked = pretend.asked.drop { $0 != "let go" }
    #expect(Array(asked.prefix(2)) == ["let go", "delete"])
  }

  @Test func whatIPhoneAnswersGoesBackAndIsKept() async {
    let host = await host(PretendStart())
    #expect(await host.carryOut(.ask(.notifications)) == .answered(.notifications, true))
    #expect(host.snapshot().allowed == [.notifications: true])
    #expect(await host.carryOut(.ask(.health)) == nil)
  }

  @Test func aPageAskedForIsOpened() async {
    let host = await host(PretendStart())
    _ = await host.carryOut(.send(.open(.tonight)))
    #expect(host.toOpen == .tonight)
  }

  @Test func pagesLookBackOverEveryNightThereIs() async {
    let night = PastNight(Night(year: 2026, month: 12, day: 20), nil)
    let host = AppHost(
      Starter(PretendStart()), phone: SaysYes(), keepers: [], sky: .toronto,
      clock: { .distantPast },
      calendar: { calendar }, past: { _, _ in [night] })
    #expect(host.snapshot().past == [night])
  }

  @Test func aPageHearsThatNobodyWasCalled() async throws {
    let host = AppHost(
      Starter(PretendStart()), phone: CallsNobody(), keepers: [], sky: .toronto,
      clock: { .distantPast },
      calendar: { calendar })
    let link = try #require(URL(string: "https://example.com"))
    for step in [PageStep.call("911"), .text("988"), .openLink(link)] {
      #expect(await host.carryOut(step) == .failed(step))
    }
    #expect(await self.host(PretendStart()).carryOut(.call("911")) == nil)
  }

  @Test func urgentOpensEverythingWithNoLockToAsk() async {
    var phone = Phone()
    phone.seat = .none
    for command in [LockCommand.unlock(.urgent), .unlockForHelp] {
      let pretend = PretendStart(phone)
      let host = await host(pretend)
      _ = await host.carryOut(.send(.lock(command)))
      // Not "open everything", which sets no timer that locks them again.
      #expect(
        pretend.asked.contains("open anyway") && !pretend.asked.contains("open everything"),
        "\(command)")
    }
  }

  @Test func withNoLockNothingReadsAsSetUp() async {
    var phone = Phone()
    phone.seat = .none
    let host = await host(PretendStart(phone))
    #expect(host.snapshot().lock.state == .broken(.filesUnusable))
  }
}
