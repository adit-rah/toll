import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// The app is opened, and iPhone hasn't said yet whether it may lock. The page says what the file says, and what
/// iPhone answers is told to it once.
@Suite(.serialized) struct PageBeforeAccessBreakerTests {
  enum Left: Sendable { case shut, open, noFile, unreadable }

  @Test(arguments: [(Left.open, Access.off), (.noFile, .allowed), (.unreadable, .off)])
  func saidByTheFileAndToldOnce(_ left: Left, _ answer: Access) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    var now = day + 7 * 3600
    if left != .open {
      now = phone.goes(to: day + 9 * 3600 + 2400)
      await phone.program(turn, isApp: false).ask(nil, .place, at: now)
      #expect(phone.within { !$0.shields.isEmpty })
    }
    phone.within { phone in
      phone.access = answer
      if left == .noFile { (phone.files, phone.shields, phone.timers) = ([:], [:], [:]) }
      if left == .unreadable { phone.saved = .unreadable }
    }
    let gate = Gate()
    defer { gate.open() }
    phone.hangs.now = { if $0 == .access { gate.pass() } }
    let (lock, at) = (phone.program(turn, isApp: true), now)
    let told = Mutex(0)
    // Whoever is told reads the page again, as the app does.
    lock.whenChanged {
      told.withLock { $0 += 1 }
      for _ in 0..<13 { _ = lock.status(at: at) }
    }
    let before = await withCheckedContinuation {
      (waiting: CheckedContinuation<LockStatus, Never>) in
      Thread.detachNewThread { waiting.resume(returning: lock.status(at: at)) }
    }
    switch left {
    case .shut: #expect(before.isLocked)
    case .open: #expect(!before.isLocked)
    case .noFile: #expect(before.state == .notSetUp(.access))
    case .unreadable: #expect(before.state != .open)
    }
    #expect(await gate.isReached())
    #expect(told.withLock { $0 } == 0)
    gate.open()
    // Nobody reads it meanwhile: a page that reads has been told by that.
    for _ in 0..<40 where told.withLock({ $0 }) == 0 {
      try await Task.sleep(for: .milliseconds(100))
    }
    try await Task.sleep(for: .seconds(3))
    let after = lock.status(at: at)
    let count = told.withLock { $0 }
    #expect(count == (after == before ? 0 : 1), "told \(count) times")
    if left == .shut, answer == .off { #expect(after.state == .broken(.accessOff)) }
    if left == .noFile, answer != .allowed { #expect(after.state == .notSetUp(.access)) }
  }
}
