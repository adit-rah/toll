import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

/// A button on the Home Screen, while the app's pages are up or before they ever were.
@MainActor struct OutsideTests {
  private let now = Date(timeIntervalSince1970: 1_798_140_000)

  private func host(_ starter: Starter, _ part: any HostedPart) -> AppHost {
    let now = now
    return AppHost(
      starter, phone: NoPhone(), keepers: [part], sky: .toronto, clock: { now },
      calendar: { .current })
  }

  @Test func theAppsOwnPartsTakeItAndThePagesGoOnHearingThem() async {
    _ = await everyTap.value
    let starter = Starter(PretendStart(Phone()))
    let part = Noting()
    let pages = host(starter, part)
    var heard = 0
    pages.changed = { heard += 1 }
    await pages.refresh()
    #expect(heard == 1, "The page is told as soon as there's something to show")
    heard = 0

    await host(starter, part).carryOut(fromOutside: .evening(.iWentOutside))
    #expect(part.taken == [.evening(.iWentOutside)])
    part.changed()
    #expect(heard == 1)
  }

  @Test func itIsCarriedOutBeforeAnyPageWasShown() async {
    _ = await everyTap.value
    let part = Noting()
    await host(Starter(PretendStart(Phone())), part).carryOut(fromOutside: .evening(.iWentOutside))
    #expect(part.taken == [.evening(.iWentOutside)])
  }

  @Test(.timeLimit(.minutes(1)))
  func theLockIsAskedWhileThePlanIsStillBeingRead() async {
    var phone = Phone()
    phone.seat = .standIn
    let gate = Gate()
    phone.planWaits = gate
    let lock = Asked()
    let starter = Starter(PretendStart(phone, standingIn: lock))
    await host(starter, Untaking()).carryOut(fromOutside: .lock(.lockNow(from: .widget)))
    #expect(lock.commands.withLock { $0 } == [.lockNow(from: .widget)])
    gate.open()
  }
}

private final class Asked: LockPart {
  let commands = Mutex([LockCommand]())

  func status(at now: Date) -> LockStatus {
    LockStatus(.open, span: nil, apps: 1, unlocksLeft: nil, version: 1)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    commands.withLock { $0.append(command) }
    return .done(status(at: now))
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

/// A part that leaves every command to the host.
@MainActor private final class Untaking: HostedPart {
  var changed: () -> Void = {}
  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  func forget() {}
}

@MainActor private final class Noting: HostedPart {
  var taken: [AppCommand] = []
  var changed: () -> Void = {}

  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    taken.append(command)
    return .done
  }
  func forget() {}
}

private struct NoPhone: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
