import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// iPhone doesn't answer the way out's call for its timer, and the app is put to sleep in the middle of it. It's
/// answered much later, when their time is over and apps are locked again.
@Suite(.serialized) struct OutLateBreakerTests {
  enum Asleep: CaseIterable { case beforeItsTaken, beforeItsRefused, afterItsTaken }

  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp], Asleep.allCases)
  func theAnswerComesAfterTheirTime(_ way: LockCommand, _ asleep: Asleep) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let app = phone.program(turn, isApp: true)
    let monitor = phone.program(turn, isApp: false)
    let start = phone.goes(to: day + 9 * 3600 + 2400)
    await app.ask(nil, at: start)
    let gate = Gate()
    defer { gate.open() }
    phone.hangsOnce(.start, gate)
    if asleep == .afterItsTaken {
      let isStarted = Mutex(false)
      // Apps are open by then, and it has more to open.
      let left = Mutex(LockNumbers.shields)
      phone.hangs.withLock {
        $0 = { call in
          if call == .start { isStarted.withLock { $0 = true } }
          guard call == .open, isStarted.withLock({ $0 }) else { return }
          let isIt = left.withLock { left in
            left -= 1
            return left == 0
          }
          if isIt { gate.pass() }
        }
      }
    }
    let out = Task {
      await onAThread {
        _ = BareWayOut(phone, disk: { [phone] in phone }).open(at: start, in: .current, way)
      }
    }
    #expect(await gate.isReached())
    #expect(try await phone.opens())
    func use(to end: Date) async {
      var now = phone.within { $0.now }
      while now < end {
        now = phone.goes(to: min(end, now + 60))
        for call in phone.within({ $0.calls(at: now) }) { await monitor.ask(nil, call, at: now) }
      }
    }
    await monitor.ask(nil, .place, at: phone.goes(to: start + 60))
    #expect(phone.within { $0.shields.isEmpty })
    let lasts: TimeInterval = way == .unlockForHelp ? 3600 : 300
    await use(to: start + lasts + 180)
    #expect(phone.within { !$0.shields.isEmpty }, "not locked again after their time")
    // The app wakes, and iPhone's answer with it.
    if asleep == .beforeItsRefused {
      phone.within { $0.refuses = { $0.name.hasPrefix("wayout.") } }
    }
    gate.open()
    await out.value
    phone.within { $0.refuses = { _ in false } }
    await use(to: start + lasts + 1800)
    #expect(phone.within { !$0.shields.isEmpty }, "open half an hour after their time")
    await use(to: day + 16 * 3600 + 3000)
    #expect(phone.within { !$0.shields.isEmpty }, "open until 6:50")
  }

  /// iPhone puts the app to sleep in the very call that opens the lock's apps, and wakes it when their time is
  /// over. Nothing can stop that call. A look at the lock is asked for right after it, and shuts them.
  @Test func asleepInsideTheCallThatOpens() async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let monitor = phone.program(turn, isApp: false)
    let start = phone.goes(to: day + 9 * 3600 + 2400)
    await phone.program(turn, isApp: true).ask(nil, at: start)
    let gate = Gate()
    defer { gate.open() }
    // The old lock's shields come first.
    let left = Mutex(OldNames.shields.count)
    phone.hangs.withLock {
      $0 = { call in
        guard call == .open else { return }
        let isIt = left.withLock { left in
          defer { left -= 1 }
          return left == 0
        }
        if isIt { gate.pass() }
      }
    }
    let looks = Mutex(0)
    let out = Task {
      await onAThread {
        _ = BareWayOut(
          phone, disk: { [phone] in phone },
          look: {
            looks.withLock { $0 += 1 }
          }
        ).open(at: start, in: .current)
      }
    }
    #expect(await gate.isReached())
    #expect(phone.within { !$0.shields.isEmpty })
    phone.goes(to: start + 3 * 3600)
    gate.open()
    await out.value
    #expect(looks.withLock { $0 } > 0)
    await monitor.ask(nil, .place, at: start + 3 * 3600)
    #expect(phone.within { !$0.shields.isEmpty })
  }
}
