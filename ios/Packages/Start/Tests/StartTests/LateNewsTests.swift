import Foundation
import LockMind
import Pages
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules
@testable import Start

/// The app's root joins them for the app, and can't be loaded here.
extension LockHere: StartingLock {
  public func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    let seed = LockSeed(start, nights: nights, count: { _ in nil })
    await begin(with: LockStart(usual: seed.usual, apps: seed.apps, nights: seed.nights), at: now)
  }
  public func inMind() -> (any LockInMind)? { BookInMind(book, in: .current) }
}

/// The lock's own way in, on a made-up iPhone, with the app's host over it.
@MainActor struct LateNewsTests {
  private let iPhone = SimPhone()
  private let host: AppHost
  private let now: Date
  private final class Heard {
    var changes = 0
    var said: [LockState] = []
  }

  init() throws {
    let iPhone = iPhone
    let zone = Calendar.current.timeZone.identifier
    iPhone.set { $0.zone = zone }
    let now = try #require(
      Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 3, hour: 14)))
    self.now = now
    // A folder of its own. On a Mac it would take the one all of them share, and wait for it.
    let folder = NSLock()
    let lock = LockHere(
      phone: "this", access: { .allowed }, lastBook: LastBook(WayOutUsed()),
      alone: { body in folder.withLock(body) },
      make: { PhoneLock(iPhone, iPhone, in: .current, $0, lastBook: $1) })
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.planFile = .aPlan
    host = AppHost(
      Starter(PretendStart(phone, real: lock)), phone: SilentPhone(), keepers: [], sky: .toronto,
      clock: { now }, calendar: { .current })
  }

  private func times(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> PageStep {
    .send(.lock(.setUsual(UsualHours(every: .init(lock: lock, unlock: unlock)))))
  }

  /// iPhone takes the timer of the next lock, so they get their answer, and refuses the others after it.
  @Test func aRefusalAfterTheAnswerReachesThePageByItself() async throws {
    await host.refresh()
    await host.fillIn()
    _ = await host.carryOut(.send(.lock(.choose(AppChoice(data: Data([1]), count: 6)))))
    _ = await host.carryOut(times(TimeOfDay(23, 10), TimeOfDay(7)))
    await host.settled()
    try await Task.sleep(for: .seconds(1.2))
    #expect(host.snapshotForPage().lock.state == .open)

    let heard = Heard()
    host.changed = { [host] in
      heard.changes += 1
      heard.said.append(host.snapshotForPage().lock.state)
    }
    iPhone.set { $0.takesTimer = { $0.hasPrefix("night.") } }
    _ = await host.carryOut(times(TimeOfDay(22, 10), TimeOfDay(6)))
    #expect(host.snapshotForPage().usual?.byWeekday[2]?.lock == TimeOfDay(22, 10))
    let began = ContinuousClock.now
    while heard.said.last != .broken(.timersRefused), began.duration(to: .now) < .seconds(5) {
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(heard.said.last == .broken(.timersRefused), "\(heard.said)")
  }
}

private struct SilentPhone: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
