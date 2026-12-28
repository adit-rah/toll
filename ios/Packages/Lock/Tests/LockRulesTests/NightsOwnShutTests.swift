import Foundation
import Promises
import Testing

@testable import LockRules

/// What the night counts and claims when its lock isn't the one holding apps.
struct NightsOwnShutTests {
  private func oneAM() throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    return lived
  }

  @Test func nothingIsOnWithAccessOff() throws {
    let lived = try oneAM()
    lived.phone.access = .off
    lived.ask(nil, .app)
    #expect(!lived.isShut && lived.status.state == .broken(.accessOff))
    #expect(lived.status.isNightsOwn != true)
  }

  @Test func nothingIsOnWithItsAppsGone() throws {
    let lived = try oneAM()
    lived.phone.appsReadable = false
    lived.ask(nil, .app)
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone))
    #expect(lived.status.isNightsOwn != true)
  }

  /// An unlock from a daytime lock at 11:09 pm, locked again after the night began at 11:10.
  @Test func aNightNeverHasLessThanNoUnlocks() throws {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(21), to: .init(23, 30)))
    )
    lived.use(to: try lived.date(7, 23, 9))
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 90)
    #expect(lived.send(.lockAgain)?.refusal == nil)
    lived.use(to: try lived.date(8, 7, 5))
    #expect(try #require(lived.book.nights.last).unlocks >= 0)
  }
}
