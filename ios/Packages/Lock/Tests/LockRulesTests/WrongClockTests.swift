import Foundation
import Promises
import Testing

@testable import LockRules

/// The clock is set forward and back. Whatever only the wrong clock began ends once it's right, and what began
/// rightly goes on to its real end, so nobody gets out of a night that way.
struct WrongClockTests {
  static let day = DaytimeLock(
    id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(12))

  /// 10:30 pm to 7 am, set up at 2 pm on November 17.
  static func setUp() throws -> Lived { try OldPromisesTests.setUp() }
  static func use(_ lived: Lived, to date: Date) { OldPromisesTests.use(lived, to: date) }
  static func set(_ lived: Lived, by hours: Double) {
    OldPromisesTests.set(lived, lived.now + hours * 3600)
  }

  /// 11:30 pm for a minute, in the afternoon.
  @Test(arguments: [0.0, 40, -40]) func whatTheWrongClockLockedOpensAndTheNightLocks(
    off: Double
  ) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 15, month: 11))
    Self.set(lived, by: 8.5)
    #expect(lived.isShut)
    Self.use(lived, to: lived.now + 60)
    Self.set(lived, by: -8.5 + off / 3600)
    #expect(!lived.isShut && lived.broken() == nil)
    Self.use(lived, to: try lived.date(17, 22, 29, month: 11))
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(17, 22, 31, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
    #expect(lived.status.span?.unlock == (try lived.date(18, 7, month: 11)))
    Self.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut)
  }

  /// It says 9:30 the next morning. The hours of that lock are still to come.
  @Test func aDaytimeLockToo() throws {
    let lived = try Self.setUp()
    lived.send(.saveDaytime(Self.day))
    Self.use(lived, to: try lived.date(17, 15, month: 11))
    Self.set(lived, by: 18.5)
    #expect(lived.isShut)
    Self.use(lived, to: lived.now + 60)
    Self.set(lived, by: -18.5)
    #expect(!lived.isShut && lived.broken() == nil)
    Self.use(lived, to: try lived.date(18, 9, 1, month: 11))
    #expect(lived.isShut)
    #expect(lived.status.span?.unlock == (try lived.date(18, 12, month: 11)))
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

  /// Set forward before the night and put right in the middle of it, at once or an hour at a time. The wrong
  /// clock began that lock, but by now it would be on anyway. So it is, until 7 on the clock they see.
  @Test(arguments: [2.0, 7], [true, false]) func forwardBeforeTheNightAndBackInItIsNoWayOut(
    _ on: Double, atOnce: Bool
  ) throws {
    let lived = try Self.setUp()
    let night = try lived.date(17, 23, 15, month: 11)
    Self.use(lived, to: night - on * 3600 - 1800)
    Self.set(lived, by: on)
    Self.use(lived, to: night + on * 3600)
    #expect(lived.isShut)
    for step in atOnce ? [on] : Array(repeating: 1, count: Int(on)) {
      Self.set(lived, by: -step)
      #expect(lived.isShut && lived.broken() == nil)
    }
    #expect(lived.now == night)
    Self.use(lived, to: try lived.date(18, 6, 59, month: 11))
    #expect(lived.isShut, "it opened early")
    Self.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut, "it was held past its end")
  }

  /// Not all the way back, or further, nobody knows what's right. The lock keeps the end it was given.
  @Test(arguments: [-5.0, -11]) func whatIsntPutRightKeepsItsEnd(_ back: Double) throws {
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

  /// "Later", chosen for tonight before the clock was wrong, is still tonight's.
  @Test func whatTheyChoseForTonightStays() throws {
    let lived = try Self.setUp()
    lived.send(.lockLater(try lived.date(17, 23, 50, month: 11)))
    Self.use(lived, to: try lived.date(17, 15, month: 11))
    Self.set(lived, by: 9.5)
    #expect(lived.isShut)
    Self.set(lived, by: 1)
    Self.set(lived, by: -10.5)
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(17, 23, 49, month: 11))
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(17, 23, 51, month: 11))
    #expect(lived.isShut)
    #expect(lived.status.span?.unlock == (try lived.date(18, 7, month: 11)))
  }

  /// "I'm up" this morning, then the clock says tonight and is put right before 7. They stay up.
  @Test func whoIsUpStaysUp() throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(18, 6, 20, month: 11))
    #expect(lived.send(.imUp)?.refusal == nil)
    Self.set(lived, by: 17)
    #expect(lived.isShut)
    Self.set(lived, by: -17)
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(18, 22, 31, month: 11))
    #expect(lived.isShut)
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
