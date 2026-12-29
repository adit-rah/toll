import Foundation
import Promises
import Testing

@testable import Keeping
@testable import SavedFiles
@testable import Start

/// What's asked of the lock is done in the order it was tapped, whoever waits for it and wherever it was
/// kept meanwhile.
@MainActor @Suite(.serialized) struct AskedInOrderTests {
  nonisolated private static func rules(_ count: Int) -> LockCommand {
    .setRules(NightRules(unlocksAWeek: count))
  }

  /// "Turn it on" at night locks at once, so it's waited for. Then they change their mind.
  @Test func whatIsWaitedForGoesBeforeWhatWasTappedLater() async throws {
    let someone = await Someone.ready("tonight")
    let host: AppHost = someone.host
    let (off, on) = (LockCommand.pause(.away, until: nil), LockCommand.resume)
    _ = await host.carryOut(.send(.lock(off)))
    await host.settled()
    someone.wait(till: 23, 45)
    await someone.front()
    await host.settled()
    try #require(!someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await host.carryOut(.send(.lock(Self.rules(5))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    let first = Task { _ = await host.carryOut(.send(.lock(on))) }
    await Someone.until {
      someone.start.asked?.read().value?.all.contains { $0.command == on } == true
    }
    let last = Task { _ = await host.carryOut(.send(.lock(off))) }
    await Someone.until {
      someone.start.asked?.read().value?.all.contains { $0.command == off } == true
    }
    someone.iPhone.stick()
    await first.value
    await last.value
    await host.settled()
    #expect(!someone.iPhone.isShut && !someone.status.isLocked, "\(someone.status.state)")
    #expect(host.snapshot().rules.unlocksAWeek == 5)
  }

  /// What the last opening left can't be read yet, and they've chosen again since.
  @Test(arguments: [(rules(5), rules(2)), (.skipTonight, .useUsualTonight)])
  func whatIsReadLateGoesOverNothingNewer(_ left: LockCommand, _ new: LockCommand) async {
    let someone = await Someone.ready("tonight")
    someone.start.asked?.write(LockAsked([.init(left, at: someone.now)]))
    let iPhone = someone.iPhone.asItIs()
    iPhone.set { $0.isFolderSealed = true }
    let next = Someone(on: iPhone)
    next.now = someone.now + 600
    await next.launch()
    _ = await next.host.carryOut(.send(.lock(new)))
    await next.host.settled()
    let (rules, state) = (next.host.snapshot().rules, next.status.state)
    iPhone.set { $0.isFolderSealed = false }
    await next.front()
    await next.host.settled()
    #expect(next.host.snapshot().rules == rules && next.status.state == state)
    let last = await next.reopened()
    #expect(last.host.snapshot().rules == rules && last.status.state == state)
    #expect(last.start.asked?.read().value == nil)
  }

  /// Two things weren't done, and the app was closed before a page could say so. The next opening says it
  /// and asks for neither again.
  @Test func aNoIsKeptUntilAPageHasSaidIt() async {
    let someone = await Someone.ready("tonight")
    let now = someone.now
    let lock = RefusingLock(SimLock(someone.iPhone)) { _ in .tooManyLockTimes }
    func opened() -> LockAhead {
      let hears = LockHears()
      hears.tellTime { now }
      return LockAhead(
        lock: lock, phone: someone.start, door: Door(), hears: hears, threads: LockThreads())
    }
    let first = opened()
    await first.takeLeft()
    let both = [Self.rules(5), .skipTonight]
    for command in both { #expect(first.take(command, at: now) != nil) }
    await first.settled()
    let kept = both.map { LockAsked.One($0, at: now, no: .tooManyLockTimes) }
    #expect(someone.start.asked?.read().value?.all == kept)

    let next = opened()
    await next.takeLeft()
    await next.settled()
    #expect(lock.sent.count == 2)
    let said = next.undone(at: now)
    #expect(said?.why == .tooManyLockTimes && said?.ids.count == 2)
    if let said { next.saw(said, at: now) }
    await next.settled()
    #expect(someone.start.asked?.read().value == nil)
    #expect(next.undone(at: now + 59) != nil && next.undone(at: now + 60) == nil)
  }

  /// The newer one can't be done, so the older one is what they get.
  @Test func anOlderChoiceHasItsTurnWhenTheNewerIsRefused() async {
    let someone = await Someone.ready("tonight")
    let now = someone.now
    let lock = RefusingLock(SimLock(someone.iPhone)) {
      $0 == Self.rules(5) ? .tooManyLockTimes : nil
    }
    let ahead = LockAhead(
      lock: lock, phone: someone.start, door: Door(), hears: LockHears(), threads: LockThreads())
    await ahead.takeLeft()
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    #expect(ahead.take(.skipTonight, at: now) != nil)
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    for count in [1, 5] { #expect(ahead.take(Self.rules(count), at: now) != nil) }
    someone.iPhone.stick()
    await ahead.settled()
    #expect(lock.sent == [.skipTonight, Self.rules(5), Self.rules(1)])
    #expect(lock.rules().unlocksAWeek == 1 && ahead.undone(at: now)?.why == .tooManyLockTimes)
  }
}
