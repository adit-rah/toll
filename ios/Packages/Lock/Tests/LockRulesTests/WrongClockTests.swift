import Foundation
import Promises
import Testing

@testable import LockRules

/// The clock is set forward or back while apps are locked. The lock goes on for as long as it had left, so nobody
/// gets out of a night that way.
struct WrongClockTests {
  /// 10:30 pm to 7 am, set up at 2 pm on November 17.
  static func setUp() throws -> Lived { try OldPromisesTests.setUp() }
  static func use(_ lived: Lived, to date: Date) { OldPromisesTests.use(lived, to: date) }
  static func set(_ lived: Lived, by hours: Double) {
    OldPromisesTests.set(lived, lived.now + hours * 3600)
  }

  /// In the night, all of it: forward and back again in one go or in two, also further back than it was.
  @Test(arguments: [
    [8.0, -8], [3, 5, -8], [8, -3, -5], [30, -30], [2, -5], [-5, 5], [-5], [9],
  ])
  func aNightThatIsOnGoesOnToItsRealEnd(_ steps: [Double]) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(18, 1, month: 11))
    var off = 0.0
    for step in steps {
      Self.set(lived, by: step)
      off += step
      #expect(lived.isShut && lived.broken() == nil, "after \(step)")
      Self.use(lived, to: lived.now + 60)
    }
    let end = try lived.date(18, 7, month: 11) + off * 3600
    Self.use(lived, to: end - 60)
    #expect(lived.isShut, "it opened early")
    Self.use(lived, to: end)
    #expect(!lived.isShut, "it was held past its end")
  }

  /// One that a clock set forward began goes on for as long as it said too, also when it's put right.
  @Test(arguments: [-5.0, -8, -11]) func aLockTheWrongClockBeganKeepsItsLength(_ back: Double)
    throws
  {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 15, month: 11))
    Self.set(lived, by: 8)
    let end = lived.now + 8 * 3600
    Self.use(lived, to: lived.now + 60)
    Self.set(lived, by: back)
    #expect(lived.isShut && lived.broken() == nil)
    Self.use(lived, to: end + back * 3600 - 60)
    #expect(lived.isShut)
    Self.use(lived, to: end + back * 3600)
    #expect(!lived.isShut)
  }

  /// "Lock now" is a tap, and it holds for as long as it said.
  @Test func whatATapLockedStays() throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 15, month: 11))
    Self.set(lived, by: 5)
    #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
    let left = try #require(lived.status.span?.unlock).timeIntervalSince(lived.now)
    Self.set(lived, by: -5)
    #expect(lived.isShut && lived.broken() == nil)
    #expect(lived.status.span?.unlock == lived.now + left)
  }
}
