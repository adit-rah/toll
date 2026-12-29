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
      let isHeld = Mutex(false)
      phone.hangs.withLock {
        $0 = { call in
          if call == .start { isStarted.withLock { $0 = true } }
          guard call == .open, isStarted.withLock({ $0 }) else { return }
          let isIt = isHeld.withLock { held in
            defer { held = true }
            return !held
          }
          if isIt { gate.pass() }
        }
      }
    }
    let out = Task {
      await onAThread {
        _ = BareWayOut(
          phone, wait: { _ in }, forget: phone.used.again,
          mark: { name in BareWayOut.mark(name) { [phone] in phone } }
        ).open(at: start, in: .current, way)
      }
    }
    #expect(await gate.isReached())
    #expect(phone.within { $0.shields.isEmpty })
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
}
