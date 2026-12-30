import Foundation
import Pages
import Promises
import Testing

@testable import Keeping
@testable import Start

/// A lock that never answers, and what may not wait for it.
@MainActor @Suite(.serialized) struct StuckLockTests {
  /// The lock is let go only later, and the app's own time stands still until it says how long it waits.
  /// So they're out within a second, however busy the computer is.
  private func isOut(
    _ someone: Someone, _ time: HeldLookTests.MadeUpTime,
    _ tap: @escaping @MainActor () async -> Void
  ) async {
    let out = Task { await tap() }
    await Someone.until { !time.limits.isEmpty }
    #expect(time.limits == [.seconds(1)])
    time.goesBy(.seconds(1))
    await out.value
    #expect(!someone.iPhone.isShut)
  }

  /// Locked for the night, and the lock is stuck on something from now on.
  private func stuck(_ time: HeldLookTests.MadeUpTime? = nil) async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    if let time { someone.countdown = time.countdown }
    // Opened again, since that's when the app takes its time from there.
    await someone.launch()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    return someone
  }

  @Test(.timeLimit(.minutes(3))) func urgentOpensWhileTheLockIsStuckAndThePageKnows() async throws {
    let time = HeldLookTests.MadeUpTime()
    let someone = try await stuck(time)
    let host: AppHost = someone.host
    await isOut(someone, time) {
      let failed = await host.carryOut(.send(.lock(.unlock(.urgent))))
      #expect(failed == nil && host.isLockSilent)
    }
    #expect(!someone.status.isLocked)
    // It's counted when the lock can again, and the page goes by the lock from there.
    someone.iPhone.stick()
    await someone.host.settled()
    await Someone.until { !someone.host.isLockSilent }
    guard case .unlocked = someone.status.state else {
      Issue.record("\(someone.status.state)")
      return
    }
    #expect(!someone.iPhone.isShut)
  }

  @Test(.timeLimit(.minutes(3))) func urgentFromAShortcutOpensToo() async throws {
    let time = HeldLookTests.MadeUpTime()
    let someone = try await stuck(time)
    let (now, calendar) = (someone.now, someone.iPhone.calendar)
    let outside = AppHost(
      someone.host.starter, phone: NobodyAsked(), keepers: [], clock: { now },
      calendar: { calendar })
    await isOut(someone, time) {
      _ = await outside.carryOut(fromOutside: .lock(.unlock(.urgent)))
      #expect(outside.isLockSilent)
    }
    someone.iPhone.stick()
    await Someone.until { !outside.isLockSilent }
    await someone.host.settled()
  }

  /// The lock never comes back, and the app is opened again: nothing that was tapped shuts apps.
  @Test func fiveMinutesGoesBeforeWhatWaits() async throws {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    someone.iPhone.startCounting()
    // The disk is slow, so what's asked waits to be written.
    someone.iPhone.stick(.save)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    let host: AppHost = someone.host
    let out = Task { await host.carryOut(.send(.lock(.unlock(.fiveMinutes)))) }
    // The minute before they open has begun.
    func hasBegun() -> Bool {
      if case .waiting = someone.start.lockPart.status(at: someone.now).state {
        true
      } else {
        false
      }
    }
    await Someone.until(hasBegun)
    #expect(hasBegun())
    someone.iPhone.stick()
    _ = await out.value
    await someone.host.settled()
  }

  private static let times = UsualHours(
    every: .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(6, 15)))
  private func left(_ someone: Someone, tries: Int?) {
    someone.start.asked?.write(
      LockAsked([
        .init(.setRules(NightRules(unlocksAWeek: 5)), at: someone.now, tries: tries),
        .init(.setUsual(Self.times), at: someone.now),
      ]))
  }

  /// Two openings ended while the lock was at the first one. The third goes on without it and says so, and
  /// does the other.
  @Test func whatEndedTheAppTwiceIsLeftOutAndSaid() async {
    let someone = await Someone.ready("tonight")
    left(someone, tries: 2)
    let next = await someone.reopened()
    let now = next.host.snapshot()
    #expect(now.rules.unlocksAWeek != 5 && now.usual == Self.times)
    #expect(now.facts.value(.lockRefused, at: now.now) == .notDone)
    #expect(next.start.asked?.read().value == nil)
  }

  /// The app gone after each thing it does. Only the one the lock was at is counted.
  @Test func onlyTheOneTheLockWasAtIsCounted() async {
    let someone = await Someone.ready("tonight")
    left(someone, tries: nil)
    var counted: Set<[Int]> = []
    for count in 0..<40 {
      let iPhone = someone.iPhone.asItIs()
      iPhone.pace.withLock { $0.left = count }
      let next = Someone(on: iPhone)
      next.now = someone.now
      await next.launch()
      await next.host.settled()
      guard let remains = iPhone.pace.withLock({ $0.remains }) else { break }
      let after = Someone(on: remains)
      after.now = someone.now
      let file = SimStart(remains, rest: PretendStart(Phone())).asked?.read().value
      counted.insert(file?.all.map { $0.tries ?? 0 } ?? [])
    }
    #expect(counted.contains([1, 0]) && counted.contains([0, 1]) || counted.contains([1]))
    #expect(counted.allSatisfy { $0.reduce(0, +) <= 1 }, "\(counted)")
  }

  /// One this version doesn't know, from a newer one that was taken off again.
  @Test func aCommandNobodyKnowsCostsOnlyItself() throws {
    let rules = LockAsked.One(
      .setRules(NightRules(unlocksAWeek: 5)), at: Date(timeIntervalSince1970: 0))
    let one = String(decoding: try JSONEncoder().encode(rules), as: UTF8.self)
    let text = #"{"all":[{"command":{"sing":{}},"at":0},"# + one + "]}"
    #expect(try JSONDecoder().decode(LockAsked.self, from: Data(text.utf8)).all == [rules])
  }

  /// Seen by nobody, it isn't used up. Once a page has said it, it stays a minute.
  @Test func aLateNoWaitsForAPageAndThenGoes() async {
    let someone = await Someone.ready("settings")
    left(someone, tries: 2)
    let next = Someone(on: someone.iPhone.asItIs())
    next.now = someone.now
    await next.launch()
    next.open(PageID("settings"))
    let isSaid = { (page: Page?) in if case .note = page?.parts.first { true } else { false } }
    #expect(isSaid(next.page))
    next.wait(minutes: 2)
    #expect(next.page != nil && !isSaid(next.page))
  }
}

private struct NobodyAsked: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// Swift's own threads are few. None is held by a lock that never answers, so taps still get one.
@MainActor @Suite(.serialized) struct FewThreadsTests {
  @Test func aStuckLockHoldsNoneOfSwiftsThreads() async throws {
    let someone = await Someone.ready("tonight")
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait, .lockSave, .save)
    let host: AppHost = someone.host
    let cores = ProcessInfo.processInfo.activeProcessorCount
    // Each asks the lock itself, and more of them than there are threads.
    let asked = (0..<cores * 2).map { _ in
      Task { await host.carryOut(together: [.send(.lock(.lockNow(from: .app)))]) }
    }
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    try await Task.sleep(for: .milliseconds(200))
    // Something that needs one of them, as every answer does.
    let isFree = await soon(Task.detached { true }, within: .seconds(2))
    #expect(isFree == true)
    someone.iPhone.stick()
    for one in asked { _ = await one.value }
    await someone.host.settled()
  }
}
