import Foundation
import Promises
import Testing

@testable import Start

/// An older ask that comes back: after a newer one was refused, on another day, or after another version of
/// the app was there in between.
@MainActor @Suite(.serialized) struct OldAskBreakerTests {
  nonisolated static let work = DaytimeLock(
    id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(20, 30), to: TimeOfDay(21, 0))
  nonisolated static func rules(_ count: Int) -> LockCommand {
    .setRules(NightRules(unlocksAWeek: count))
  }
  struct Pair: Sendable, CustomTestStringConvertible {
    var before: LockCommand?
    var first: LockCommand
    var back: LockCommand
    var testDescription: String { "\(first), then \(back)" }
  }
  nonisolated static let pairs = [
    Pair(first: .skipTonight, back: .useUsualTonight),
    Pair(first: .lockLater(Date(timeIntervalSince1970: 1_772_596_800)), back: .useUsualTonight),
    Pair(
      before: .saveDaytime(work), first: .skipDaytimeToday(work.id), back: .unskipDaytime(work.id)),
    Pair(first: .pause(.away, until: nil), back: .resume),
    Pair(first: .saveDaytime(work), back: .deleteDaytime(work.id)),
  ]

  private struct How: Equatable {
    var state: LockState
    var span: Span?
    var tonight: String
    var skipped: String
    var daytime: [DaytimeLock]
    var rules: NightRules
    var usual: UsualHours?
    @MainActor init(_ someone: Someone) {
      let now = someone.host.snapshot()
      (state, span) = (now.lock.state, now.lock.span)
      (tonight, skipped) = ("\(now.lock.tonight as Any)", "\(now.lock.skippedToday)")
      (rules, usual, daytime) = (now.rules, now.usual, now.daytime)
    }
  }

  /// They tap something and take it back, all while the lock is stuck on something else. With the app
  /// closed in between too.
  @Test(arguments: pairs, [false, true])
  func whatTheyTookBackStaysBack(_ pair: Pair, _ isClosed: Bool) async {
    let start = await Someone.ready("tonight", hour: 14)
    if let before = pair.before {
      _ = await start.host.carryOut(.send(.lock(before)))
      await start.host.settled()
    }
    let quick = await start.reopened()
    for command in [pair.first, pair.back] {
      _ = await quick.host.carryOut(.send(.lock(command)))
      await quick.host.settled()
    }
    var slow = await start.reopened()
    slow.iPhone.startCounting()
    slow.iPhone.stick(.lockWait)
    _ = await slow.host.carryOut(.send(.lock(Self.rules(5))))
    await Someone.until { slow.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    let host: AppHost = slow.host
    for command in [pair.first, pair.back] {
      // One that the lock won't do waits for it.
      Task { _ = await host.carryOut(.send(.lock(command))) }
      try? await Task.sleep(for: .milliseconds(200))
      // On a busy computer the tap may not even have begun by then.
      await Someone.until { slow.hasWrittenDown(command) }
      #expect(slow.hasWrittenDown(command))
    }
    if isClosed {
      let old = slow
      slow = await old.reopened()
      old.iPhone.stick()
    } else {
      slow.iPhone.stick()
    }
    await slow.host.settled()
    _ = await quick.host.carryOut(.send(.lock(Self.rules(5))))
    await quick.host.settled()
    #expect(How(slow) == How(quick))
    #expect(slow.host.snapshot().refusalSaid == quick.host.snapshot().refusalSaid)
  }

  /// "Skip tonight" from yesterday evening has its turn today, since today's isn't done.
  @Test func yesterdaysSkipDoesntSkipTonight() async {
    let someone = await Someone.ready("tonight", hour: 20)
    someone.start.asked?.write(LockAsked([.init(.skipTonight, at: someone.now)]))
    let iPhone = someone.iPhone.asItIs()
    let next = Someone(on: iPhone)
    next.now = someone.now + 18 * 3600
    iPhone.set { $0.ticks += 18 * 3600 }
    let lock = RefusingLock(SimLock(iPhone)) { _ in nil }
    let times = LockCommand.tonight(Span(lock: next.now + 8 * 3600, unlock: next.now + 16 * 3600))
    lock.refuses { $0 == times ? .tooManyLockTimes : nil }
    let hears = LockHears()
    let now = next.now
    hears.tellTime { now }
    let ahead = LockAhead(
      lock: lock, phone: SimStart(iPhone, rest: PretendStart(Phone())), door: Door(), hears: hears,
      threads: LockThreads())
    await ahead.look(at: now)
    let before = ahead.status(at: now).span
    #expect(ahead.take(times, at: now) != nil)
    await ahead.takeLeft()
    await ahead.settled()
    #expect(ahead.status(at: now).span == before && ahead.status(at: now).tonight == nil)
  }

  /// The file couldn't be read when they chose again, and what they chose then isn't done. What was
  /// answered before that is, or they're told so.
  @Test func anOlderAnswerIsntDroppedForOneThatIsRefused() async {
    let someone = await Someone.ready("tonight")
    let now = someone.now
    someone.start.asked?.write(LockAsked([.init(Self.rules(5), at: now - 600)]))
    someone.iPhone.set { $0.isFolderSealed = true }
    let lock = RefusingLock(SimLock(someone.iPhone)) {
      $0 == Self.rules(1) ? .tooManyLockTimes : nil
    }
    let hears = LockHears()
    hears.tellTime { now }
    let ahead = LockAhead(
      lock: lock, phone: someone.start, door: Door(), hears: hears, threads: LockThreads())
    await ahead.takeLeft()
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    #expect(ahead.take(.skipTonight, at: now) != nil)
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    #expect(ahead.take(Self.rules(1), at: now) != nil)
    someone.iPhone.set { $0.isFolderSealed = false }
    await ahead.takeLeft()
    someone.iPhone.stick()
    await ahead.settled()
    #expect(lock.rules().unlocksAWeek == 5, "\(lock.sent)")
  }

  /// This version left an ask in the file. A version that knows nothing of that file was there for a day,
  /// and they chose again in it. Then this one is back.
  @Test(arguments: pairs + [Pair(first: rules(5), back: rules(2))])
  func anotherVersionsNewerChoiceStays(_ pair: Pair) async {
    let someone = await Someone.ready("tonight", hour: 14)
    if let before = pair.before {
      _ = await someone.host.carryOut(.send(.lock(before)))
      await someone.host.settled()
    }
    let asked = LockAsked([.init(pair.first, at: someone.now)], openedBy: "this")
    let old = SimLock(someone.iPhone)
    for command in [pair.first, pair.back] {
      someone.now += 600
      someone.iPhone.set { $0.ticks += 600 }
      _ = await old.send(command, at: someone.now)
    }
    someone.iPhone.set { $0.openedBefore = "an older one" }
    let without = await someone.reopened()
    someone.start.asked?.write(asked)
    let with = await someone.reopened()
    #expect(How(with) == How(without))
    // It doesn't come back at the opening after that, when this version was the last one there.
    with.iPhone.set { $0.openedBefore = "this" }
    #expect(How(await with.reopened()) == How(without))
  }

  /// The app was updated since, and nobody chose anything in between.
  @Test func anUpdateLosesNothing() async {
    let someone = await Someone.ready("tonight", hour: 14)
    someone.start.asked?.write(
      LockAsked([.init(Self.rules(5), at: someone.now)], openedBy: "the one before"))
    someone.iPhone.set { $0.openedBefore = "the one before" }
    let next = await someone.reopened()
    await next.host.settled()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
  }
}

extension Someone {
  fileprivate func hasWrittenDown(_ command: LockCommand) -> Bool {
    guard case .value(let asked) = start.asked?.read() else { return false }
    return asked.all.contains { $0.command == command }
  }
}
