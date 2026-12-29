import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// A look is waiting for Screen Time when someone uses the bare way out, whose own timer then waits for the
/// same. The look goes on first, and the list of timers it gets says nothing of the way out.
@Suite(.serialized) struct WayOutInsideTests {
  @Test(arguments: [false, true]) func theLookShutsNothing(isMonitor: Bool) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let app = phone.program(turn, isApp: true)
    let night = phone.goes(to: day + 9 * 3600 + 2400)
    await app.ask(nil, at: night)
    #expect(phone.within { !$0.shields.isEmpty })

    let (looks, timer) = (Gate(), Gate())
    defer { for gate in [looks, timer] { gate.open() } }
    let isLook = Mutex(true)
    phone.hangs.withLock {
      $0 = { call in
        let isFirst = isLook.withLock { first in
          defer { if call == .list { first = false } }
          return first && call == .list
        }
        if isFirst { looks.pass() }
        if call == .start { timer.pass() }
      }
    }
    let look = Task {
      if isMonitor {
        await phone.program(turn, isApp: false).ask(nil, .place, at: night)
      } else {
        await app.ask(nil, at: night)
      }
    }
    #expect(await looks.isReached())
    async let out = onAThread {
      BareWayOut(phone, wait: { _ in }, forget: phone.used.again)
        .open(at: night, in: .current).locksAgain
    }
    #expect(await timer.isReached())
    #expect(phone.within { $0.shields.isEmpty })
    looks.open()
    _ = await look.value
    // Another program can't know yet. The way out opens them once more when it has its timer.
    if !isMonitor {
      #expect(phone.within { $0.shields.isEmpty })
      #expect(!app.status(at: night).isLocked)
    }
    timer.open()
    #expect(await out != nil)
    #expect(phone.within { $0.shields.isEmpty })
    // Its timer still locks them.
    phone.goes(to: night + 120)
    await app.ask(nil, at: night + 120)
    #expect(phone.within { $0.shields.isEmpty })
    phone.goes(to: night + 330)
    await phone.program(turn, isApp: false).ask(nil, .tap, at: night + 330)
    #expect(phone.within { !$0.shields.isEmpty })
  }

  /// Someone's way out on one phone says nothing about another.
  @Test func phonesKnowNothingOfEachOther() async throws {
    let (phone, app, day) = try await StaleMemoryBreakerTests.setUp()
    let (other, _, _) = try await StaleMemoryBreakerTests.setUp()
    let now = day + 9 * 3600 + 2400
    await app.ask(nil, at: now)
    #expect(app.status(at: now).isLocked)
    _ = BareWayOut(other, wait: { _ in }, forget: other.used.again).open(at: now, in: .current)
    #expect(app.status(at: now).isLocked && phone.within { !$0.shields.isEmpty })
  }
}
