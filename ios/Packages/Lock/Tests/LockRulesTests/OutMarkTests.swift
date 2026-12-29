import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// The bare way out has opened apps, and then iPhone never takes its timer, or the app ends right there. A look
/// was going on, in the app or in the monitor.
@Suite(.serialized) struct OutMarkTests {
  private struct Night {
    let phone: CountedPhone
    let turn = OneAtATime()
    let app: LockHere
    let now: Date
    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      self.phone = phone
      app = phone.program(turn, isApp: true)
      now = phone.goes(to: day + 9 * 3600 + 2400)
      await app.ask(nil, at: now)
      #expect(phone.within { !$0.shields.isEmpty })
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    /// The way out up to asking for its timer, which never comes back while the gate is shut.
    func out(_ gate: Gate) -> Task<Void, Never> {
      phone.hangsOnce(.start, gate)
      return Task {
        _ = BareWayOut(
          phone, wait: { _ in }, forget: phone.used.again,
          mark: { name in BareWayOut.mark(name) { [phone] in phone } }
        ).open(at: now, in: .current)
      }
    }
    /// Only iPhone's own calls wake the lock.
    func use(for time: TimeInterval) async {
      let start = phone.within { $0.now }
      for minute in 1...Int(time / 60) {
        let now = phone.goes(to: start + Double(minute) * 60)
        for call in phone.within({ $0.calls(at: now) }) {
          await phone.program(turn, isApp: false).ask(nil, call, at: now)
        }
      }
    }
  }

  /// The look is held at each of its calls while they're let out.
  @Test(arguments: [false, true]) func heldAnywhere(isMonitor: Bool) async throws {
    var wrong: [Int] = []
    for step in 0..<200 {
      let all = try await Night()
      let (held, timer) = (Gate(), Gate())
      defer { for gate in [held, timer] { gate.open() } }
      let left = Mutex(step)
      all.phone.hangs.withLock {
        $0 = { _ in
          let isIt = left.withLock { left in
            defer { left -= 1 }
            return left == 0
          }
          if isIt { held.pass() }
        }
      }
      let program = isMonitor ? all.phone.program(all.turn, isApp: false) : all.app
      let isOver = Mutex(false)
      let look = Task {
        // Everything is set again, so it has the most calls.
        await program.ask(nil, .timer("night.2310-0700", isStart: true), at: all.now)
        isOver.withLock { $0 = true }
      }
      while held.held == 0, !isOver.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(1)) }
      guard held.held == 1 else { break }
      _ = all.out(timer)
      #expect(await timer.isReached())
      #expect(!all.isShut)
      held.open()
      await look.value
      if all.isShut { wrong.append(step) }
    }
    #expect(wrong.isEmpty, "shut again after being held at \(wrong)")
  }

  /// Nothing is left of the way out but its mark.
  @Test(arguments: [false, true]) func theAppEnded(isOpenedAgain: Bool) async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    _ = all.out(gate)
    #expect(await gate.isReached())
    let later = all.phone.goes(to: all.now + 30)
    let next = all.phone.program(all.turn, isApp: isOpenedAgain)
    await next.ask(nil, isOpenedAgain ? .app : .place, at: later)
    await next.isDone()
    #expect(!all.isShut)
    #expect(all.phone.within { $0.timers.keys.contains { $0.hasPrefix("relock.") } })
    #expect(all.phone.within { $0.files[LockFiles.out] } == nil)
    await all.use(for: 240)
    #expect(!all.isShut)
    await all.use(for: 180)
    #expect(all.isShut)
    #expect(all.app.book.note?.urgent == 1)
  }

  /// A disk that never answers holds nobody up.
  @Test func theDiskIsStuck() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    let phone = all.phone
    let now = all.now
    #expect(
      await isDoneAnyway {
        _ = BareWayOut(
          phone, wait: { _ in },
          mark: { name in
            BareWayOut.mark(name) {
              gate.pass()
              return nil
            }
          }
        ).open(at: now, in: .current)
      })
    #expect(!all.isShut)
  }
}
