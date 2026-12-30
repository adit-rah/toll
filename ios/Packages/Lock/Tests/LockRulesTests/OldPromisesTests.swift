import Foundation
import Promises
import Testing

@testable import LockRules

/// What the lock before this one promised about clocks, places and the end of a lock. This one keeps it too.
struct OldPromisesTests {
  static func setUp(_ lock: TimeOfDay = .init(22, 30), zone: String = "Europe/London") throws
    -> Lived
  {
    let lived = Lived(zone)
    try lived.go(17, 14, month: 11)
    lived.phone.ticks = Ticks(boot: "a", seconds: 5 * 86_400)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: lock, unlock: .init(7)))))
    return lived
  }
  /// The phone's own seconds go on too.
  static func use(_ lived: Lived, _ seconds: Double) {
    let end = lived.now + seconds
    while lived.now < end {
      let step = min(60, end.timeIntervalSince(lived.now))
      lived.phone.ticks?.seconds += step
      lived.now += step
      lived.hear()
    }
  }
  static func use(_ lived: Lived, to end: Date) { use(lived, end.timeIntervalSince(lived.now)) }
  /// Somebody sets the clock and opens the app.
  static func set(_ lived: Lived, _ date: Date) {
    lived.now = date
    lived.hear()
    lived.ask(nil)
  }

  static let jumps: [[(Int, Int, Int)]] = [
    [(18, 8, 0)], [(18, 6, 59)], [(18, 10, 0), (18, 10, 1)], [(18, 8, 0), (18, 6, 59)],
  ]
  /// The clock is set on, once or twice, and back to what it is. Tonight still locks, and ends at 7. What the
  /// wrong clock locks by day keeps its length (`WrongClockTests`), so here it's over by then.
  @Test(arguments: jumps.indices, [15, 18]) func aClockSetOnAndBackSkipsNoNight(
    _ index: Int, hour: Int
  ) throws {
    let lived = try Self.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(12))))
    Self.use(lived, to: try lived.date(17, hour, 5, month: 11))
    let start = lived.now
    var gone = 0.0
    for (day, hour, minute) in Self.jumps[index] {
      Self.set(lived, try lived.date(day, hour, minute, month: 11))
      Self.use(lived, 60)
      gone += 60
    }
    Self.set(lived, start + gone)
    Self.use(lived, to: try lived.date(17, 22, 29, month: 11))
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(17, 22, 31, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
    Self.use(lived, to: try lived.date(18, 6, 59, month: 11))
    #expect(lived.isShut)
    Self.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut)
  }

  /// An hour slow, and put right in the afternoon, or two hours fast from the evening on.
  @Test(arguments: [(15, 3600.0), (20, 7200.0)] as [(Int, Double)]) func aWrongClockEndsOnTime(
    _ hour: Int, on: Double
  ) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, hour, 45, month: 11))
    Self.set(lived, lived.now + on)
    Self.use(lived, to: try lived.date(17, 22, 46, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
    Self.use(lived, to: try lived.date(18, 7, month: 11))
    #expect(!lived.isShut)
  }

  /// Set on by half an hour or by 8 hours while locked. It ends after as long as it had left, wherever they are.
  @Test(arguments: [1800.0, 28_800.0], ["Europe/London", "Asia/Tokyo"])
  func setOnWhileLockedItEndsByRealTime(_ on: Double, zone: String) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(17, 23, month: 11))
    let left = try lived.date(18, 7, month: 11).timeIntervalSince(lived.now)
    lived.calendar.timeZone = try #require(TimeZone(identifier: zone))
    Self.set(lived, lived.now + on)
    Self.use(lived, left - 60)
    #expect(lived.isShut && lived.broken() == nil)
    Self.use(lived, 120)
    #expect(!lived.isShut)
  }

  /// Restarted in the night with the clock set to the evening before: it isn't held for longer than a night.
  @Test func setBackAcrossARestartItsNoLongerThanANight() throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(18, 2, month: 11))
    lived.phone.ticks = Ticks(boot: "b", seconds: 60)
    Self.set(lived, try lived.date(17, 13, 45, month: 11))
    #expect(!lived.isShut && lived.broken() == nil)
  }

  /// Every call of the morning is missed, and the first after them comes at noon, before anybody has unlocked the
  /// iPhone, or after.
  @Test(arguments: [true, false]) func noonOpensWhatTheMorningMissed(isRead: Bool) throws {
    let lived = try Self.setUp()
    Self.use(lived, to: try lived.date(18, 2, month: 11))
    if !isRead { lived.phone.saved = .unreadable }
    let noon = try lived.date(18, 13, month: 11)
    lived.phone.ticks = Ticks(boot: "b", seconds: 600)
    lived.now = noon
    let name = try #require(lived.phone.timers.keys.first { $0 == LockBook.middayName })
    lived.ask(nil, .timer(name, isStart: true))
    #expect(!lived.isShut)
  }

  /// "Not now" ends by itself in the middle of a daytime lock's hours. Those stay unlocked, and the next one locks.
  @Test func whatBeganWhileItWasOffStaysOpen() throws {
    let lived = try Self.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(17))))
    let until = try lived.date(18, 12, month: 11)
    lived.send(.pause(.away, until: until))
    Self.use(lived, to: try lived.date(18, 8, month: 11))
    #expect(!lived.isShut)
    Self.use(lived, to: until + 3600)
    #expect(!lived.isShut)
    Self.use(lived, to: try lived.date(18, 22, 31, month: 11))
    #expect(lived.isShut && lived.broken() == nil)
  }
}
