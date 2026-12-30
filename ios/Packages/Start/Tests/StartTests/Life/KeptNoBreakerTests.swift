import Foundation
import HomePages
import Promises
import Synchronization
import Testing

@testable import Start

/// The lock's "no" that waits to be seen, and the taps that wait for each other.
@MainActor @Suite(.serialized) struct KeptNoBreakerTests {
  private static let rules = LockCommand.setRules(NightRules(unlocksAWeek: 5))

  /// Does `taps` with the lock stuck, and then has the lock find no room.
  private func refuse(
    _ host: AppHost, _ iPhone: SimPhone, _ taps: () async -> Void
  ) async {
    iPhone.stick(.lockWait)
    await taps()
    iPhone.set { $0.isFull = true }
    iPhone.stick()
    await host.settled()
    try? await Task.sleep(for: .milliseconds(100))
    iPhone.set { $0.isFull = false }
  }

  private func phrase(_ why: LockAnswer.Refusal?) -> String {
    why.map { TonightWords().refusal($0).text.replacingOccurrences(of: "\u{a0}", with: " ") } ?? "-"
  }

  /// They tap it again and it's done, a moment later. Nothing says any more that it can't be.
  @Test(arguments: [false, true]) func itGoesOnceTheSameThingIsDone(_ wasAway: Bool) async throws {
    let someone = await Someone.ready("settings")
    var leaving: Task<Void, Never>?
    await refuse(someone.host, someone.iPhone) {
      _ = await someone.host.carryOut(.send(.lock(Self.rules)))
      // Leaving waits for the lock, so nobody waits for the leaving.
      if wasAway { leaving = Task { await someone.goAway() } }
      try? await Task.sleep(for: .milliseconds(50))
    }
    await leaving?.value
    if wasAway {
      // Done from outside the app, such as with a shortcut, before they're back.
      let (now, calendar) = (someone.now, someone.iPhone.calendar)
      let outside = AppHost(
        someone.host.starter, phone: Nobody(), keepers: [], clock: { now }, calendar: { calendar })
      _ = await outside.carryOut(fromOutside: .lock(Self.rules))
      await someone.front()
    } else {
      try #require(someone.host.snapshot().refusalSaid != nil)
      _ = await someone.host.carryOut(.send(.lock(Self.rules)))
      await someone.host.settled()
    }
    let now = someone.host.snapshot()
    try #require(now.rules.unlocksAWeek == 5)
    #expect(now.refusalSaid == nil)
  }

  @Test(arguments: ["tonight", "settings", "unlocks", "lock-times"])
  func aPageSaysItOnce(_ page: String) async throws {
    let someone = await Someone.ready("unlocks")
    await refuse(someone.host, someone.iPhone) {
      _ = await someone.host.carryOut(.send(.lock(Self.rules)))
      someone.open(PageID(page))
    }
    let words = phrase(try #require(someone.host.snapshot().refusalSaid))
    #expect(someone.page?.shown.count { $0 == words } == 1)
  }

  /// iPhone woke the app at night, and the lock wouldn't skip a night that had begun. They open the app the
  /// next morning, when nothing is locked: the page doesn't say that it is.
  @Test func aNoFromTheNightIsStillTrueInTheMorning() async throws {
    let someone = await Someone.ready("tonight")
    someone.start.asked?.write(
      LockAsked([
        .init(.skipTonight, at: someone.now)
      ]))
    someone.wait(till: 23, 45)
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    let start = SimStart(someone.iPhone, rest: PretendStart(phone))
    let calendar = someone.iPhone.calendar
    let host = AppHost(
      Starter(start), phone: Nobody(), keepers: [], sky: .toronto,
      clock: { MainActor.assumeIsolated { someone.now } }, calendar: { calendar })
    await host.wake()
    someone.wait(till: 9)
    await host.refresh()
    await host.fillIn()
    let now = host.snapshot()
    try #require(!now.lock.isLocked)
    #expect(
      ![.alreadyLocked, .nothingToUndo].contains(now.refusalSaid), "\(phrase(now.refusalSaid))")
  }

  /// Everything is deleted while the lock is still at something, and that something ends badly.
  @Test func nothingFromBeforeADeletionIsSaidAfterIt() async throws {
    let someone = await Someone.ready("tonight")
    let iPhone = someone.iPhone
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.planFile = .aPlan
    let start = PretendStart(
      phone, real: SimLock(iPhone),
      onDelete: { _ in iPhone.set { ($0.files, $0.shields, $0.timers) = ([:], [], [:]) } })
    let (now, calendar) = (someone.now, iPhone.calendar)
    let host = AppHost(
      Starter(start), phone: Nobody(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    await host.fillIn()
    iPhone.startCounting()
    iPhone.stick(.lockWait)
    _ = await host.carryOut(.send(.lock(Self.rules)))
    await Someone.until { iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    let deletion = Task { await host.carryOut(.send(.lock(.deleteEverything))) }
    // Longer than a deletion waits for it.
    try await Task.sleep(for: .seconds(4))
    iPhone.set { $0.isFull = true }
    iPhone.stick()
    _ = await deletion.value
    try await Task.sleep(for: .milliseconds(300))
    #expect(host.snapshot().refusalSaid == nil)
  }

  // MARK: One tap after another

  /// Thirty taps, some while the lock is stuck. Each comes back, and the last of each kind stands.
  @Test(arguments: 0..<6) func everyTapComesBackAndTheLastStands(_ seed: Int) async {
    let someone = await Someone.ready("tonight")
    let host: AppHost = someone.host
    var dice = SystemRandomNumberGenerator()
    let done = Mutex(0)
    var last: (dims: TimeOfDay?, rules: Int?) = (nil, nil)
    for step in 0..<30 {
      if step % 7 == seed { someone.iPhone.stick(.lockWait) }
      if step % 7 == (seed + 3) % 7 { someone.iPhone.stick() }
      let command: AppCommand
      if Bool.random(using: &dice) {
        let time = TimeOfDay(20, 30 + step % 25)
        last.dims = time
        command = .plan(.setLine(.dimLights, time, ends: nil))
      } else {
        last.rules = 1 + step % 6
        command = .lock(.setRules(NightRules(unlocksAWeek: 1 + step % 6)))
      }
      Task {
        _ = await host.carryOut(together: [.send(command)])
        done.withLock { $0 += 1 }
      }
      if step % 4 == 0 { try? await Task.sleep(for: .milliseconds(20)) }
    }
    someone.iPhone.stick()
    await Someone.until { done.withLock { $0 } == 30 }
    #expect(done.withLock { $0 } == 30)
    await host.settled()
    if let dims = last.dims { #expect(someone.dims == dims) }
    if let rules = last.rules { #expect(host.snapshot().rules.unlocksAWeek == rules) }
    let next = await someone.reopened()
    if let dims = last.dims { #expect(next.dims == dims) }
  }

  /// Apple's sheet is open for as long as someone looks at it. Pages turn, and everything else works.
  @Test func aPurchaseHoldsNothingElse() async throws {
    let someone = await Someone.ready("tonight")
    let till = SlowPart()
    let (now, calendar) = (someone.now, someone.iPhone.calendar)
    let host = AppHost(
      someone.host.starter, phone: Nobody(), keepers: [till], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    await host.fillIn()
    let window = AppCommand.window(.choseFree(WindowID(rawValue: "lake")))
    // No time goes by for the app while the sheet is open.
    let time = HeldLookTests.MadeUpTime()
    let paying = Countdown.$current.withValue(time.countdown) {
      Task { await host.carryOut(together: [.send(window)]) }
    }
    await Someone.until { till.isAsked }
    let times = [TimeOfDay(21, 5), TimeOfDay(21, 10), TimeOfDay(21, 15)]
    let taps = Countdown.$current.withValue(time.countdown) {
      Task {
        for time in times {
          _ = await host.carryOut(together: [.send(.plan(.setLine(.dimLights, time, ends: nil)))])
        }
      }
    }
    // The sheet is let go only below, so taps that end at all didn't wait for it. How long they take says
    // only how busy the computer is.
    let areDone = await soon(taps, within: .seconds(60)) != nil
    #expect(areDone)
    guard areDone else { return till.letGo() }
    await Someone.until { someone.dimsOnDisk(TimeOfDay(21, 15)) }
    let next = await someone.reopened()
    #expect(next.dims == times.last)
    till.letGo()
    _ = await paying.value
  }
}

/// Pays for as long as the test says.
@MainActor private final class SlowPart: HostedPart {
  private(set) var isAsked = false
  var changed: () -> Void = {}
  func fill(_ snapshot: inout Snapshot) {}
  func forget() async {}
  private var waiting: CheckedContinuation<Void, Never>?
  func letGo() {
    waiting?.resume()
    waiting = nil
  }
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .window = command else { return nil }
    isAsked = true
    await withCheckedContinuation { waiting = $0 }
    return .done
  }
}

private struct Nobody: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
