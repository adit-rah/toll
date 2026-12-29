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
    func out(_ gate: Gate, _ way: LockCommand = .unlock(.urgent)) -> Task<Void, Never> {
      let noted = phone.hangs.withLock { $0 }
      phone.hangsOnce(.start, gate)
      phone.hangs.withLock { hangs in
        let once = hangs
        hangs = { call in
          noted?(call)
          once?(call)
        }
      }
      return Task {
        _ = BareWayOut(
          phone, wait: { _ in }, forget: phone.used.again,
          mark: { name in BareWayOut.mark(name) { [phone] in phone } }
        ).open(at: phone.within { $0.now }, in: .current, way)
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

  /// The look is held at each of its calls while they're let out. One that's shutting apps by then can't be
  /// called back. It's the only one, and the very next call opens them again: on an iPhone that's some
  /// thousandths of a second.
  @Test(arguments: [false, true]) func heldAnywhere(isMonitor: Bool) async throws {
    var wrong: [Int] = []
    var shutLate = 0
    for step in 0..<200 {
      let all = try await Night()
      let (held, timer) = (Gate(), Gate())
      defer { for gate in [held, timer] { gate.open() } }
      let left = Mutex(step)
      let calls = Mutex<[CountedPhone.Call]>([])
      all.phone.hangs.withLock {
        $0 = { call in
          let isIt = left.withLock { left in
            defer { left -= 1 }
            return left == 0
          }
          // Those before it were made before they were let out.
          calls.withLock { $0 = isIt ? [call] : $0 + [call] }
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
      // Without the way out's own.
      calls.withLock { $0 = Array($0.prefix(1)) }
      held.open()
      await look.value
      if all.isShut { wrong.append(step) }
      let after = calls.withLock { $0 }
      if let index = after.firstIndex(of: .shut) {
        shutLate += 1
        #expect(index == 0 && after.dropFirst().first == .open, "held at \(step): \(after)")
        #expect(after.filter { $0 == .shut }.count == 1, "held at \(step): \(after)")
      }
    }
    #expect(shutLate > 0)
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

  /// "I'm up", half an hour before the unlock time. Then the app ends.
  @Test func theyreUp() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    all.phone.goes(to: all.now + 6 * 3600 + 3000)
    _ = all.out(gate, .imUp)
    #expect(await gate.isReached())
    #expect(!all.isShut)
    all.phone.goes(to: all.now + 6 * 3600 + 3060)
    await all.phone.program(all.turn, isApp: false).ask(
      nil, .place, at: all.phone.within { $0.now })
    for _ in 0..<12 {
      #expect(!all.isShut)
      await all.use(for: 300)
    }
    #expect(all.app.book.note?.end == .imUp || all.app.book.nights.last?.urgent == 0)
  }
  /// Hours before that it's too early. The lock couldn't say so, and it counts as any other way out.
  @Test func upInTheMiddleOfTheNight() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    _ = all.out(gate, .imUp)
    #expect(await gate.isReached())
    let monitor = all.phone.program(all.turn, isApp: false)
    for seconds in [30.0, 60] {
      await monitor.ask(nil, .place, at: all.phone.goes(to: all.now + seconds))
      #expect(!all.isShut)
    }
    await all.use(for: 300)
    #expect(all.isShut && all.app.book.note?.urgent == 1)
  }
  /// A call for help is open for its hour, and nothing says that it was one.
  @Test func helpLastsItsHour() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    _ = all.out(gate, .unlockForHelp)
    #expect(await gate.isReached())
    await all.phone.program(all.turn, isApp: false).ask(
      nil, .place, at: all.phone.goes(to: all.now + 60))
    await all.use(for: 3300)
    #expect(!all.isShut && all.app.book.note?.urgent == 0)
    await all.use(for: 600)
    #expect(all.isShut)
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
