import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// What none of the made-up lives come across.
struct BreakerTests {
  /// Set up in the afternoon, on an iPhone that's given times on the wall.
  func person(_ zone: String, month: Int, day: Int) throws -> Lived {
    let lived = Lived(zone, onIPhone: true)
    try lived.go(day, 14, month: month)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    return lived
  }

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay) -> DaytimeLock {
    DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: from, to: to)
  }

  struct Skipped: CustomTestStringConvertible, Sendable {
    let zone: String
    let month: Int
    let day: Int
    let from: TimeOfDay
    let to: TimeOfDay
    var testDescription: String { "\(zone) \(from.digits)-\(to.digits)" }
  }

  /// A lock of an hour or less that begins in the hour the clocks skip. Its end is skipped too, or is
  /// the moment the gap ends, so the next one is taken, a day later.
  @Test(
    arguments: [
      Skipped(zone: "America/Los_Angeles", month: 3, day: 7, from: .init(2), to: .init(3)),
      Skipped(zone: "Europe/London", month: 3, day: 28, from: .init(1, 15), to: .init(1, 45)),
      Skipped(zone: "America/Santiago", month: 9, day: 5, from: .init(0), to: .init(1)),
    ], [true, false])
  func aLockInTheHourThatIsSkippedIsntHalfADay(skipped: Skipped, isDaytime: Bool) throws {
    let lived = try person(skipped.zone, month: skipped.month, day: skipped.day)
    if isDaytime {
      lived.send(.saveDaytime(daytime(skipped.from, skipped.to)))
    } else {
      lived.send(.setUsual(UsualHours(every: .init(lock: skipped.from, unlock: skipped.to))))
    }
    lived.use(to: try lived.date(skipped.day + 1, 4, 30, month: skipped.month))
    #expect(!lived.isShut, "until \(String(describing: lived.status.span?.unlock))")
  }

  /// The earlier lock's timers are gone and its shield isn't. The first look writes the book and is
  /// stopped before it lifts that shield. With a book nobody looks for one again, and no way out does.
  @Test func anOldShieldWithoutTimersIsLiftedAfterAStoppedStart() throws {
    let start = LockStart(
      usual: UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7))),
      apps: AppChoice(data: Data([1]), count: 6))
    for steps in 0..<20 {
      let lived = Lived()
      try lived.go(8, 9)
      (lived.phone.saved, lived.phone.oldShut) = (.earlier, true)
      lived.phone.steps = steps
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      lived.phone.steps = nil
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      lived.use(to: try lived.date(9, 1))
      #expect(lived.send(.unlock(.urgent))?.refusal == nil)
      #expect(!lived.isShut, "stopped after \(steps) steps, and shut after \"It's urgent\"")
    }
  }

  /// An update drops the clock change of this night. The zone keeps its name, and from here on it
  /// counts as Phoenix does. 7 am is still 7 am, for a night that's on and for one with its own times.
  @Test(arguments: [(23, 50), (20, 0)])
  func aChangeThatIsDroppedDoesntMoveTheMorning(hour: Int, minute: Int) throws {
    let lived = try person("America/Los_Angeles", month: 10, day: 31)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    #expect(lived.send(.lockLater(try lived.date(31, 23, 40, month: 10)))?.refusal == nil)
    lived.use(to: try lived.date(31, hour, minute, month: 10))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Phoenix"))
    try lived.edit { $0["zone"] = "America/Phoenix" }
    lived.use(to: try lived.date(1, 6, 59, month: 11))
    #expect(lived.isShut)
    lived.use(to: try lived.date(1, 7, 1, month: 11))
    #expect(!lived.isShut, "until \(String(describing: lived.status.span?.unlock))")
  }

  /// Someone who sleeps by day, with three daytime locks on that end before the night does. iPhone
  /// calls and says there are no timers, so each of the four needs one, and three are asked for.
  @Test func theNightIsntTheOneThatGivesWay() throws {
    let lived = try person("America/Toronto", month: 12, day: 7)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(9), unlock: .init(17)))))
    for (from, to) in [(10, 12), (11, 13), (11, 14)] {
      lived.send(.saveDaytime(daytime(.init(from), .init(to))))
    }
    lived.use(to: try lived.date(8, 11, 30))
    #expect(lived.book.night != nil && lived.book.daytimeOn.count == 3)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.hidesTimers = true
    lived.ask(nil, .timer("day.1100-1300", isStart: false))
    phone.hidesTimers = false
    #expect(lived.book.night != nil, "\(lived.book.daytimeOn.count) daytime locks are still on")
    lived.use(to: try lived.date(8, 16))
    #expect(lived.isShut)
  }
}
