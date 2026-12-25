import Foundation
import Promises
import Testing

@testable import LockRules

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
    var testDescription: String { "\(lock.digits)-\(unlock.digits) at \(tap.digits)" }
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
  enum Way: CaseIterable { case typed, fromHealth, appsLast, accessLast, newTimes }

  let apps = AppChoice(data: Data([1]), count: 6)

  func at(_ time: TimeOfDay, _ day: Int = 15, _ lived: Lived) throws -> Date {
    try lived.date(day, time.hour, time.minute)
  }

  /// At the moment after the tap that starts it.
  func start(_ one: Case, _ way: Way) throws -> Lived {
    let lived = Lived()
    let tap = try at(one.tap, 15, lived)
    lived.now = tap - 6 * 3600
    lived.begin()
    if way != .appsLast { lived.ask(.choose(apps)) }
    if way == .accessLast { lived.phone.access = .notAsked }
    switch way {
    case .typed:
      // Hours before anyone taps "Start", and more than once.
      lived.send(.pause(.chosen, until: nil))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(20), unlock: .init(5)))))
      lived.now += 3600
      lived.send(.setUsual(one.hours))
      lived.use(to: tap)
      lived.send(.resume)
    case .newTimes:
      let before = one.tap.adding(120)
      lived.send(.setUsual(UsualHours(every: .init(lock: before, unlock: before.adding(480)))))
      lived.now = tap
      lived.send(.setUsual(one.hours))
    case .fromHealth, .appsLast, .accessLast:
      lived.now = tap
      lived.send(.setUsual(one.hours))
      if way == .appsLast { lived.ask(.choose(apps)) }
      lived.phone.access = .allowed
      lived.ask(nil)
    }
    return lived
  }

  @Test(arguments: noon + atNight, Way.allCases)
  func theFirstLockIsTheNextStart(one: Case, way: Way) throws {
    let lived = try start(one, way)
    let next = try at(one.lock, 15 + one.days, lived)
    #expect(lived.status.state == .open && lived.status.span?.lock == next)
    #expect(!lived.isShut && lived.broken() == nil)
    lived.use(to: next - 60)
    #expect(!lived.isShut && lived.status.state == .open)
    // Nobody missed or skipped a night.
    #expect(lived.book.nights.allSatisfy { $0.whyNotDue == .notSetUp || $0.locked })
    lived.use(to: next)
    #expect(lived.isShut && lived.broken() == nil)
  }

  @Test(arguments: noon + atNight, Way.allCases)
  func lockNowJoinsTheHoursThatHaveBegun(one: Case, way: Way) throws {
    let lived = try start(one, way)
    let answer = lived.send(.lockNow(from: .app))
    guard one.hasBegun else {
      // Over 6 hours before.
      #expect(answer?.refusal == .tooEarly && !lived.isShut)
      return
    }
    let end = try at(one.unlock, one.unlock > one.tap ? 15 : 16, lived)
    #expect(answer?.refusal == nil && lived.isShut && lived.broken() == nil)
    #expect(lived.status.span == Span(lock: lived.now, unlock: end))
    let night = lived.book.night?.night
    lived.now += 5
    lived.send(.undo(from: .app))
    #expect(!lived.isShut)
    lived.send(.lockNow(from: .app))
    lived.use(to: end - 60)
    #expect(lived.isShut)
    lived.use(to: end + 60)
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.book.nights.last?.night == night && lived.book.nights.last?.locked == true)
    #expect(Set(lived.book.nights.map(\.night)).count == lived.book.nights.count)
  }

  /// It's the next lock that's skipped or moved, and the one after stays as it was.
  @Test(arguments: noon) func aSkipIsForTheNextStart(one: Case) throws {
    let lived = try start(one, .fromHealth)
    let next = try at(one.lock, 15 + one.days, lived)
    for _ in 0..<2 { #expect(lived.send(.skipTonight)?.refusal == nil) }
    #expect(lived.status.state == .skipped && !lived.isShut)
    let other = Lived(copying: lived)
    other.send(.useUsualTonight)
    #expect(!other.isShut && other.status.span?.lock == next)
    lived.use(to: next + 60)
    #expect(!lived.isShut && lived.status.state == .skipped)
    lived.use(to: next + 86_400)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The one that was skipped has begun. Skipping the next one doesn't bring it back.
  @Test func aSecondSkipDoesntLockOnTheSpot() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 22)
    lived.send(.skipTonight)
    lived.use(to: try lived.date(8, 1))
    lived.send(.skipTonight)
    #expect(!lived.isShut && lived.status.state == .skipped)
    lived.use(to: try lived.date(9, 12))
    #expect(!lived.isShut)
    #expect(lived.book.nights.suffix(2).map(\.whyNotDue) == [.skipped, .skipped])
    lived.use(to: try lived.date(9, 23, 10))
    #expect(lived.isShut)
  }

  /// Cut short first, or with usual times that end later since: a skip is for the whole night.
  @Test(arguments: [true, false]) func aSkipLastsAllNight(isCutShort: Bool) throws {
    let lived = try Lived.setUp()
    if isCutShort {
      let short = Span(lock: try lived.date(7, 23), unlock: try lived.date(8, 5))
      #expect(lived.send(.tonight(short))?.refusal == nil)
    }
    lived.send(.skipTonight)
    if !isCutShort {
      lived.use(to: try lived.date(8, 1))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(9)))))
    }
    lived.use(to: try lived.date(8, 12))
    #expect(!lived.isShut)
    #expect(lived.book.nights.map(\.whyNotDue) == [.skipped])
    lived.use(to: try lived.date(8, 23, 30))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Locked by hand, and past the usual lock time since. Later times don't make it end early.
  @Test func newTimesDontOpenALockThatHasBegun() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 22)
    lived.send(.lockNow(from: .app))
    lived.use(to: try lived.date(7, 22, 30))
    guard case .locked(let locked) = lived.status.state else {
      Issue.record("it isn't locked")
      return
    }
    #expect(try locked.locksAgain == lived.date(7, 23, 10))
    lived.use(to: try lived.date(7, 23, 30))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(1), unlock: .init(7)))))
    #expect(lived.send(.endEarlyLock)?.refusal == .tooLate)
    lived.use(to: try lived.date(8, 0, 30))
    #expect(lived.isShut && lived.broken() == nil)
  }

  @Test(arguments: noon) func laterAndEarlyAreForTheNextStart(one: Case) throws {
    let lived = try start(one, .fromHealth)
    let next = try at(one.lock, 15 + one.days, lived)
    #expect(lived.send(.lockLater(next + 3600))?.refusal == nil)
    #expect(lived.status.span?.lock == next + 3600)
    #expect(lived.send(.turnIn(next - 3600, with: UUID()))?.refusal == nil)
    #expect(lived.status.span?.lock == next - 3600 && !lived.isShut)
  }

  /// A lock that's on refuses all of them, and says why.
  @Test(arguments: noon.filter(\.hasBegun)) func whileItsOnNothingMovesIt(one: Case) throws {
    let lived = try start(one, .fromHealth)
    lived.use(to: try at(one.tap, 16, lived))
    #expect(lived.isShut)
    for command in [LockCommand.skipTonight, .lockLater(lived.now + 3600)] {
      #expect(lived.send(command)?.refusal == .alreadyLocked && lived.isShut)
    }
  }

  /// Someone already set up turns it back on in the middle of the night, and it's on.
  @Test func aLaterPauseIsAsBefore() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: nil))
    lived.use(to: try lived.date(8, 2))
    #expect(!lived.isShut)
    lived.send(.resume)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// A daytime lock too: made, turned on or changed in its own hours, it starts the next day.
  @Test func aDaytimeLockDoesntStartOnTheSpot() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 10))
    var study = DaytimeLock(
      id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(12))
    lived.send(.saveDaytime(study))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(9, 10))
    #expect(lived.isShut)
    // Changed while it's on, it ends as it would have, and the new times are for tomorrow.
    study.to = .init(14)
    #expect(lived.send(.saveDaytime(study))?.isFromMorning == true)
    lived.use(to: try lived.date(9, 12))
    #expect(!lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(9, 13))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(10, 13))
    #expect(lived.isShut && lived.broken() == nil)
  }
}
