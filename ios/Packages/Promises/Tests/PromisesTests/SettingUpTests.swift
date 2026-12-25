import Foundation
import Promises
import StandIns
import Testing

/// Setting up, new times and a skip never lock anyone's apps on the spot, whenever they sleep. These
/// are tapped around noon, where one night becomes the next.
struct SettingUpTests {
  struct Case: CustomTestStringConvertible, Sendable {
    let lock: TimeOfDay
    let unlock: TimeOfDay
    let tap: TimeOfDay
    /// Days from the tap to the next start, and whether the hours have begun.
    let days: Int
    let hasBegun: Bool
    var hours: UsualHours { UsualHours(every: .init(lock: lock, unlock: unlock)) }
    var testDescription: String {
      "\(lock.hour):\(lock.minute) to \(unlock.hour) at \(tap.hour):\(tap.minute)"
    }
  }
  static let noon = [TimeOfDay(11, 59), .init(12), .init(12, 1)].flatMap { tap in
    [
      Case(lock: .init(10, 30), unlock: .init(18), tap: tap, days: 1, hasBegun: true),
      Case(lock: .init(6), unlock: .init(14), tap: tap, days: 1, hasBegun: true),
      Case(lock: .init(23), unlock: .init(7), tap: tap, days: 0, hasBegun: false),
      Case(lock: .init(2, 30), unlock: .init(10), tap: tap, days: 1, hasBegun: false),
    ]
  }
  static let atNight = [
    Case(lock: .init(10, 30), unlock: .init(18), tap: .init(13), days: 1, hasBegun: true),
    Case(lock: .init(23, 10), unlock: .init(7), tap: .init(23, 30), days: 1, hasBegun: true),
    Case(lock: .init(23, 10), unlock: .init(7), tap: .init(1, 30), days: 0, hasBegun: true),
    Case(lock: .init(23, 10), unlock: .init(7), tap: .init(5, 30), days: 0, hasBegun: true),
  ]
  enum Way: CaseIterable { case typed, fromHealth, newTimes }

  let calendar = People.losesTrack.calendar

  func at(_ time: TimeOfDay, _ day: Int = 15) throws -> Date {
    try #require(
      calendar.date(
        from: DateComponents(year: 2026, month: 12, day: day, hour: time.hour, minute: time.minute))
    )
  }

  /// The lock at the moment after the tap that starts it.
  func start(_ one: Case, _ way: Way) async throws -> StandInLock {
    let lock = StandInLock(People.losesTrack)
    let tap = try at(one.tap)
    if way == .newTimes {
      let before = one.tap.adding(120)
      let old = UsualHours(every: .init(lock: before, unlock: before.adding(480)))
      _ = await lock.send(.deleteEverything, at: tap - 7200)
      _ = await lock.send(.setUsual(old), at: tap - 7200)
    } else {
      _ = await lock.send(.deleteEverything, at: tap - 7200)
    }
    if way == .typed {
      // Hours before anyone taps "Start", and more than once.
      _ = await lock.send(.pause(.chosen, until: nil), at: tap - 6 * 3600)
      let other = UsualHours(every: .init(lock: .init(20), unlock: .init(5)))
      _ = await lock.send(.setUsual(other), at: tap - 6 * 3600)
      _ = await lock.send(.setUsual(one.hours), at: tap - 5 * 3600)
      _ = await lock.send(.resume, at: tap)
    } else {
      _ = await lock.send(.setUsual(one.hours), at: tap)
    }
    return lock
  }

  @Test(arguments: noon + atNight, Way.allCases)
  func theFirstLockIsTheNextStart(one: Case, way: Way) async throws {
    let lock = try await start(one, way)
    let tap = try at(one.tap)
    let next = try at(one.lock, 15 + one.days)
    #expect(lock.status(at: tap).state == .open && lock.status(at: tap).span?.lock == next)
    #expect(lock.status(at: next - 60).state == .open && lock.status(at: next).isLocked)
  }

  @Test(arguments: noon + atNight, Way.allCases)
  func lockNowJoinsTheHoursThatHaveBegun(one: Case, way: Way) async throws {
    let lock = try await start(one, way)
    let tap = try at(one.tap)
    let answer = await lock.send(.lockNow(from: .app), at: tap)
    guard one.hasBegun else {
      // Over 6 hours before.
      #expect(answer == .refused(.tooEarly, lock.status(at: tap)))
      return
    }
    let end = try at(one.unlock, one.unlock > one.tap ? 15 : 16)
    #expect(answer.status.isLocked && answer.status.span == Span(lock: tap, unlock: end))
    #expect(!lock.status(at: end).isLocked)
    _ = await lock.send(.undo(from: .app), at: tap + 5)
    #expect(lock.status(at: tap + 5).state == .open)
  }

  /// It's the next lock that's skipped or moved, and the one after stays as it was.
  @Test(arguments: noon) func aSkipIsForTheNextStart(one: Case) async throws {
    let lock = try await start(one, .fromHealth)
    let tap = try at(one.tap)
    let next = try at(one.lock, 15 + one.days)
    for _ in 0..<2 { _ = await lock.send(.skipTonight, at: tap) }
    #expect(lock.status(at: tap).state == .skipped && !lock.status(at: next).isLocked)
    #expect(lock.status(at: next + 86_400).isLocked)
    _ = await lock.send(.useUsualTonight, at: tap)
    #expect(lock.status(at: tap).span?.lock == next && lock.status(at: next).isLocked)
  }

  @Test(arguments: noon) func laterAndEarlyAreForTheNextStart(one: Case) async throws {
    let lock = try await start(one, .fromHealth)
    let tap = try at(one.tap)
    let next = try at(one.lock, 15 + one.days)
    _ = await lock.send(.lockLater(next + 3600), at: tap)
    #expect(lock.status(at: tap).span?.lock == next + 3600)
    _ = await lock.send(.turnIn(next - 3600, with: UUID()), at: tap)
    #expect(lock.status(at: tap).span?.lock == next - 3600)
  }

  /// A lock that's on refuses all of them, and says why.
  @Test(arguments: noon.filter(\.hasBegun)) func whileItsOnNothingMovesIt(one: Case) async throws {
    let lock = try await start(one, .fromHealth)
    let tap = try at(one.tap, 16)
    #expect(lock.status(at: tap).isLocked)
    for command in [LockCommand.skipTonight, .lockLater(tap + 3600)] {
      #expect(await lock.send(command, at: tap) == .refused(.alreadyLocked, lock.status(at: tap)))
    }
  }

  /// Someone already set up turns it back on in the middle of the night, and it's on.
  @Test func aLaterPauseIsAsBefore() async throws {
    let lock = StandInLock(People.losesTrack)
    let night = try at(.init(2), 16)
    _ = await lock.send(.pause(.chosen, until: nil), at: night - 12 * 3600)
    _ = await lock.send(.resume, at: night)
    #expect(lock.status(at: night).isLocked)
  }
}
