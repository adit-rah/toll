import Foundation
import Promises
import Testing

@testable import LockRules

/// The phone was off, or restarted, and its clock was set before anything looked at the lock. Nothing
/// on the phone says so, and the clock on the wall is all there is to go by.
struct RestartHidesTests {
  /// The phone counts its own seconds too, from its last start.
  private func use(_ lived: Lived, to date: Date, boot: String, since start: Date) {
    lived.phone.ticks = Ticks(boot: boot, seconds: date.timeIntervalSince(start))
    lived.use(to: date)
  }

  /// Locked since 11:10 pm, last looked at 1:00 am, and restarted three hours later.
  private func restarted(clockSetBy hours: Double) throws -> (Lived, start: Date) {
    let lived = try Lived.setUp()
    let first = lived.now
    use(lived, to: try lived.date(7, 23, 10), boot: "1", since: first)
    use(lived, to: try lived.date(8, 1), boot: "1", since: first)
    lived.ask(nil)
    let start = try lived.date(8, 4) + hours * 3600
    lived.phone.ticks = Ticks(boot: "2", seconds: 60)
    lived.skip(to: start + 60)
    lived.ask(nil)
    return (lived, start)
  }

  @Test(arguments: [-2, -1, 0, 1, 2.0])
  func theEndIsWhatTheClockSays(hours: Double) throws {
    let (lived, start) = try restarted(clockSetBy: hours)
    let end = try lived.date(8, 7)
    #expect(lived.isShut && lived.book.night?.span.unlock == end)
    use(lived, to: end, boot: "2", since: start)
    #expect(!lived.isShut)
  }

  @Test func backPastTheLastLookAppsOpen() throws {
    let (lived, _) = try restarted(clockSetBy: -4)
    #expect(!lived.isShut)
  }
}
