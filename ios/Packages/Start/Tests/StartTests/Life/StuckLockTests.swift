import Foundation
import Promises
import Testing

@testable import Keeping
@testable import Start

/// A lock that never answers, and what may not wait for it.
@MainActor @Suite(.serialized) struct StuckLockTests {
  /// Locked for the night, and the lock is stuck on something from now on.
  private func stuck() async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    try #require(someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    return someone
  }

  @Test func urgentOpensWithinTwoSecondsAndThePageKnows() async throws {
    let someone = try await stuck()
    let began = ContinuousClock.now
    let failed = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(failed == nil && began.duration(to: .now) < .seconds(2))
    #expect(!someone.iPhone.isShut)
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

  @Test func urgentFromAShortcutOpensToo() async throws {
    let someone = try await stuck()
    let (now, calendar) = (someone.now, someone.iPhone.calendar)
    let outside = AppHost(
      someone.host.starter, phone: NobodyAsked(), keepers: [], clock: { now },
      calendar: { calendar })
    let began = ContinuousClock.now
    _ = await outside.carryOut(fromOutside: .lock(.unlock(.urgent)))
    #expect(!someone.iPhone.isShut && began.duration(to: .now) < .seconds(2))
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

  /// It ended the app twice, so the third opening goes on without it.
  @Test func aNoteThatEndsTheAppIsDroppedAfterTwoOpenings() async {
    let someone = await Someone.ready("tonight")
    let rules = LockCommand.setRules(NightRules(unlocksAWeek: 5))
    var tries: [Int?] = []
    someone.start.asked?.write(LockAsked([.init(rules, at: someone.now)]))
    for _ in 0..<2 {
      someone.iPhone.startCounting()
      someone.iPhone.stick(.lockWait)
      let next = Someone(on: someone.iPhone)
      next.now = someone.now
      let opening = Task { await next.launch() }
      await Someone.until { someone.start.asked?.read().value?.all.first?.tries == tries.count + 1 }
      let read = someone.start.asked?.read().value
      tries.append(read?.all.first?.tries)
      someone.iPhone.stick()
      await opening.value
      // As the app that ended left it.
      if let read { someone.start.asked?.write(read) }
      someone.iPhone.startCounting()
    }
    #expect(tries == [1, 2])
    #expect(
      someone.start.asked?.read().value?.due(
        at: someone.now, someone.start.lockPart, in: someone.iPhone.calendar) == [])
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
    await someone.host.leave()
    someone.host.saysLate(.tooManyLockTimes)
    _ = someone.page
    someone.wait(minutes: 90)
    await someone.front()
    let said = someone.page
    someone.wait(minutes: 2)
    let after = someone.page
    #expect(after != nil && said?.parts.count == (after?.parts.count ?? 0) + 1)
    #expect(said.map { Array($0.parts.dropFirst()) } == after?.parts)
    guard case .note = said?.parts.first else {
      Issue.record("\(String(describing: said?.parts.first))")
      return
    }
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
