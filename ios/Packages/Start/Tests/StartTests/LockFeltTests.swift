import AllPages
import Foundation
import Promises
import SavedFiles
import Synchronization
import Testing

@testable import Start
@testable import StartKeepers

/// Locking is felt when someone did it with a tap in the app, and at no other time.
@MainActor struct LockFeltTests {
  private let now = Date(timeIntervalSince1970: 1_798_140_000)

  private func host(_ lock: Turning, _ part: any HostedPart) async -> AppHost {
    var phone = Phone()
    phone.seat = .standIn
    let now = now
    let host = AppHost(
      Starter(PretendStart(phone, standingIn: lock)), phone: SilentPhone(), keepers: [part],
      sky: .toronto, clock: { now }, calendar: { .current })
    await host.refresh()
    return host
  }

  @Test func aTapThatLocksIsFeltOnce() async {
    _ = await everyTap.value
    let felt = Felt()
    let pages = await host(
      Turning(), LockFeelKeeper(kept: nil, files: PlainFiles(PhoneDisk()), feel: felt.note))
    _ = await pages.carryOut(.send(.lock(.lockNow(from: .app))))
    _ = await pages.carryOut(.send(.lock(.lockNow(from: .app))))
    // On a fresh phone the vibration is on and the note off.
    #expect(felt.all == [[true, false]])
  }

  @Test func aWidgetsLockIsSilent() async {
    _ = await everyTap.value
    let felt = Felt()
    let pages = await host(
      Turning(), LockFeelKeeper(kept: nil, files: PlainFiles(PhoneDisk()), feel: felt.note))
    await pages.carryOut(fromOutside: .lock(.lockNow(from: .widget)))
    #expect(felt.all.isEmpty)
  }

  @Test func theNoteIsASoundFileThatEndsInSilence() {
    let wave = LockNote.wave()
    #expect(wave.prefix(4) == Data("RIFF".utf8) && wave.count > 44 + LockNote.rate)
    #expect(wave.suffix(2) == Data([0, 0]))
  }

  @Test func noPageStandsInForOneThatIsDrawn() {
    let drawn = Set(AllPages.features.flatMap { $0.pages })
    #expect(NotBuilt.pages.filter(drawn.contains) == [])
  }
}

@MainActor private final class Felt {
  var all: [[Bool]] = []
  func note(_ vibrate: Bool, _ note: Bool) { all.append([vibrate, note]) }
}

/// A lock that is open until it's told to lock.
private final class Turning: LockPart {
  private let isLocked = Mutex(false)

  func status(at now: Date) -> LockStatus {
    let state: LockState = isLocked.withLock { $0 } ? .locked(.init(since: now)) : .open
    return LockStatus(state, span: nil, apps: 1, unlocksLeft: nil, version: 1)
  }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .lockNow = command { isLocked.withLock { $0 = true } }
    return .done(status(at: now))
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { nil }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

private struct SilentPhone: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
