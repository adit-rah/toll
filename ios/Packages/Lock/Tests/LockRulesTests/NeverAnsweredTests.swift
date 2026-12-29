import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Screen Time is another program, and may never answer. The app goes on: its tasks share a few threads,
/// and none of those may be held. Each made-up phone here has a folder of its own. On one phone, a look that
/// never ends has the lock's file, and the next command waits for it.
@Suite(.serialized) struct NeverAnsweredTests {
  enum Held: CaseIterable { case page, rest, command, begin }

  @Test(arguments: Held.allCases) func theAppGoesOn(held: Held) async throws {
    let count = 2 * ProcessInfo.processInfo.activeProcessorCount + 2
    var stuck: [(CountedPhone, LockHere)] = []
    for _ in 0..<count {
      let (phone, lock, _) = try await CallsTests.setUp()
      stuck.append((phone, held == .begin ? phone.here : lock))
    }
    let (_, well, day) = try await CallsTests.setUp()
    let gate = Gate()
    defer { gate.open() }
    let now = day + 60
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))
    for (phone, lock) in stuck {
      switch held {
      case .page:
        phone.hangsOnce(.ask, gate)
        _ = lock.status(at: now)
      case .rest:
        // The old timer goes only after the answer.
        phone.hangsOnce(.stop, gate)
        #expect(await lock.ask(.setUsual(hours), at: now)?.refusal == nil)
      case .command:
        phone.hangsOnce(.shut, gate)
        Task { await lock.ask(.lockNow(from: .app), at: now + 7 * 3600) }
      case .begin:
        phone.hangsOnce(.list, gate)
        Task { await lock.begin(with: LockStart(usual: nil, apps: AppChoice()), at: now) }
      }
    }
    #expect(await gate.isReached(count))
    let isDone = await isDoneAnyway {
      await withTaskGroup(of: Void.self) { all in
        for _ in 0..<count { all.addTask { await Task.yield() } }
      }
      _ = await well.ask(.lockNow(from: .app), at: now + 7 * 3600)
      _ = await well.ask(.unlock(.urgent), at: now + 7 * 3600 + 1)
    }
    #expect(isDone && !well.status(at: now + 7 * 3600 + 1).isLocked)
  }

  /// What the last answer didn't wait for never ends. The pages go on, and so does the way out that needs no
  /// file. The next command doesn't.
  @Test func aRestThatNeverEndsHasTheFile() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let gate = Gate()
    defer { gate.open() }
    // The old timer goes only after the answer.
    phone.hangsOnce(.stop, gate)
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))
    #expect(await lock.ask(.setUsual(hours), at: day + 1)?.refusal == nil)
    #expect(await gate.isReached())
    for _ in 0..<13 { #expect(lock.status(at: day + 2).state == .open) }

    let evening = day + 7 * 3600
    let isAnswered = Mutex(false)
    let next = Task {
      let answer = await lock.ask(.lockNow(from: .app), at: evening)
      isAnswered.withLock { $0 = true }
      return answer
    }
    // An app is shut all the same.
    phone.shut(PhoneLock.shield(0), AppChoice(data: Data([1]), count: 6))
    let isOut = await isDoneAnyway {
      await onAThread {
        _ = BareWayOut(phone, wait: { _ in }, forget: phone.used.again)
          .open(at: evening + 1, in: .current)
      }
    }
    #expect(isOut && phone.within { $0.shields.isEmpty })
    withKnownIssue("the file is held during calls to Screen Time, so the next command waits") {
      #expect(isAnswered.withLock { $0 })
    }
    gate.open()
    #expect(await next.value?.refusal == nil)
    await lock.isDone()
    // It's heard after the way out, so apps stay open, and a timer locks them.
    #expect(phone.within { $0.shields.isEmpty })
    #expect(phone.within { $0.timers.keys.contains { $0.hasPrefix(LockBook.relockName) } })
  }

  /// Every page after it is answered, no second one is asked, and nobody waits: neither a way out on the
  /// same phone nor the monitor.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp])
  func nobodyWaitsForAnAskBehindAPage(command: LockCommand) async throws {
    let (phone, app, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let lock = phone.program(turn, isApp: true)
    let now = day + 9 * 3600 + 600
    phone.goes(to: now)
    await app.ask(nil, at: now)
    await lock.ask(nil, at: now)
    let gate = Gate()
    defer { gate.open() }
    phone.hangsOnce(.ask, gate)
    for _ in 0..<13 { #expect(lock.status(at: now + 1).isLocked) }
    #expect(await gate.isReached())
    let isDone = await isDoneAnyway {
      await lock.ask(command, at: now + 60)
      await phone.program(turn, isApp: false).ask(nil, .place, at: now + 61)
    }
    let asked = gate.held
    // "I need 5 minutes" has been taken, and opens after its own minute.
    let isLater = command == .unlock(.fiveMinutes)
    #expect(isDone && asked == 1)
    #expect(lock.status(at: now + 61).isLocked == isLater)
    #expect(phone.within { $0.shields.isEmpty } == !isLater)
    guard isLater else { return }
    phone.goes(to: now + 121)
    await phone.program(turn, isApp: false).ask(nil, .place, at: now + 121)
    #expect(phone.within { $0.shields.isEmpty })
  }
}
