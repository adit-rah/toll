import Foundation
import Promises
import Testing

@testable import LockRules

/// A phone that doesn't say whether it was restarted, only how long it has been on.
struct ClockTests {
  func locked(on seconds: Double) throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.ticks = Ticks(boot: nil, seconds: seconds)
    lived.ask(nil)
    return lived
  }

  @Test func aClockSetForwardDoesntUnlock() throws {
    let lived = try locked(on: 2 * 86_400)
    lived.now += 8 * 3600
    lived.phone.ticks?.seconds += 60
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
    let left = try #require(lived.book.night).span.unlock.timeIntervalSince(lived.now)
    #expect(abs(left - 21_540) < 1)
  }

  @Test func aRestartIsNoClockSetForward() throws {
    let lived = try locked(on: 600)
    lived.now += 3 * 3600
    lived.phone.ticks?.seconds = 2 * 3600
    lived.ask(nil)
    let unlock = try lived.date(8, 7)
    #expect(lived.isShut && lived.book.night?.span.unlock == unlock)
    #expect(!lived.book.faults.contains { $0.kind == .clockMoved })
  }

  @Test func aClockSetBackOpens() throws {
    let lived = try locked(on: 2 * 86_400)
    lived.now -= 5 * 3600
    lived.phone.ticks?.seconds += 60
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
  }
}
