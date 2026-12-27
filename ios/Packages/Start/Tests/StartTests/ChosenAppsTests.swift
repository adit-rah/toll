import Foundation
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
private let now = Date(timeIntervalSince1970: 1_798_140_000)

/// Remembers the apps it's given, or takes none.
private final class Holds: LockPart {
  let apps = Mutex(0)
  let takes: Bool
  init(takes: Bool) { self.takes = takes }

  func status(at now: Date) -> LockStatus {
    LockStatus(.open, span: nil, apps: apps.withLock { $0 }, unlocksLeft: nil, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    guard takes else { return .refused(.readOnly, status(at: now)) }
    if case .choose(let chosen, _) = command { apps.withLock { $0 = chosen.count } }
    return .done(status(at: now))
  }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

private struct Chooses: AskingPhone {
  let count: Int?
  func ask(_ question: SystemQuestion) async -> Bool? { question == .chooseApps ? false : nil }
  func chooseApps(_ question: SystemQuestion) async -> AppChoice? {
    count.map { AppChoice(data: Data([1]), count: $0) }
  }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

@MainActor struct ChosenAppsTests {
  private func host(_ starter: Starter, _ count: Int?) -> AppHost {
    AppHost(
      starter, phone: Chooses(count: count), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
  }

  private func starter(_ lock: Holds) -> Starter {
    var phone = Phone()
    phone.seat = .standIn
    return Starter(PretendStart(phone, standingIn: lock))
  }

  /// iPhone's question makes the app draw itself again, and that makes another host and drops it.
  @Test func theyReachTheLockHoweverManyHostsWereMadeSince() async {
    let lock = Holds(takes: true)
    let starter = starter(lock)
    let onScreen = host(starter, 4)
    await onScreen.refresh()
    _ = host(starter, 4)
    #expect(await onScreen.carryOut(.ask(.chooseApps)) == .answered(.chooseApps, true))
    #expect(lock.apps.withLock { $0 } == 4 && onScreen.snapshot().lock.apps == 4)
  }

  @Test func aPageIsNeverToldTheyWereKeptWhenTheyWerent() async {
    let host = host(starter(Holds(takes: false)), 4)
    await host.refresh()
    #expect(await host.carryOut(.ask(.chooseApps)) == .answered(.chooseApps, false))
  }

  @Test func closingTheListChangesNothing() async {
    let lock = Holds(takes: true)
    let host = host(starter(lock), nil)
    await host.refresh()
    #expect(await host.carryOut(.ask(.chooseApps)) == .answered(.chooseApps, false))
    #expect(lock.apps.withLock { $0 } == 0)
  }
}
