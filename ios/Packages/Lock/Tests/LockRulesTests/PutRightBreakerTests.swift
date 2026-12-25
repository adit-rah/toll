import Foundation
import Promises
import Testing

@testable import LockRules

/// Settings with a lock's last minutes left, and a clock that goes back right after a choice.
struct PutRightBreakerTests {
  let study = UUID()

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay) -> DaytimeLock {
    DaytimeLock(id: study, name: "", weekdays: Set(1...7), from: from, to: to)
  }

  /// The phone's own seconds go on too.
  func use(_ lived: Lived, to date: Date) {
    while lived.now < date {
      lived.phone.ticks?.seconds += 60
      lived.use(to: lived.now + 60)
    }
  }

  /// Unused all night and picked up at 6:50, so it's too late to lock. A later end doesn't lock it.
  @Test func aLaterEndInTheLastMinutes() throws {
    let lived = try Lived.setUp()
    lived.now = try lived.date(8, 6, 50)
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(9)))))
    #expect(!lived.isShut, "until \(String(describing: lived.status.span?.unlock))")
  }

  @Test func aLaterEndInTheLastMinutesOfADaytimeLock() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.now = try lived.date(8, 15, 50)
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.send(.saveDaytime(daytime(.init(15), .init(18))))
    #expect(!lived.isShut)
  }

  enum Chosen: CaseIterable { case setUp, newTimes, imUp, savedDaytime }

  /// Inside hours that have begun, apps were left open. The phone then sets its clock back a little.
  @Test(arguments: Chosen.allCases, [2.0, 600])
  func aSmallStepDoesntLockOnTheSpot(chosen: Chosen, back: Double) throws {
    let apps = AppChoice(data: Data([1]), count: 6)
    let hours = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))
    let lived = chosen == .setUp ? Lived() : try Lived.setUp()
    switch chosen {
    case .setUp:
      try lived.go(8, 1)
      lived.begin()
      lived.ask(.choose(apps))
      lived.send(.setUsual(hours))
    case .newTimes:
      lived.use(to: try lived.date(7, 22))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(21), unlock: .init(7)))))
    case .imUp:
      lived.use(to: try lived.date(8, 6, 20))
      #expect(lived.send(.imUp)?.refusal == nil)
    case .savedDaytime:
      lived.use(to: try lived.date(8, 15))
      lived.send(.saveDaytime(daytime(.init(14), .init(18))))
    }
    #expect(!lived.isShut)
    lived.now -= back
    lived.ask(nil)
    #expect(!lived.isShut, "\(chosen), \(back) seconds back")
  }

  /// "Later", then a pause. After the clock goes back both were chosen at the same moment.
  @Test(arguments: [2.0, 600]) func aPauseStillWinsOverAnEarlierChoice(back: Double) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.send(.lockLater(try lived.date(7, 23, 40)))
    lived.now += 1
    lived.send(.pause(.chosen, until: nil))
    lived.now -= back
    lived.ask(nil)
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut)
  }

  /// One day ahead for one night, and put right. The night after it is told like any other.
  @Test func afterOneDayAheadTheNextNightIsTold() throws {
    let lived = try Lived.setUp()
    lived.now += 86_400
    lived.use(to: try lived.date(9, 14))
    lived.now -= 86_400
    lived.ask(nil)
    lived.use(to: try lived.date(9, 1))
    lived.send(.unlock(.urgent))
    lived.use(to: try lived.date(9, 12))
    let told = lived.book.nights.last
    #expect(told?.night == .dec(8) && told?.urgent == 1, "\(String(describing: told))")
  }

  /// Skipped just after midnight, for that day.
  @Test func aDaytimeSkipAfterMidnight() throws {
    let lived = try Lived.setUp(lock: .init(2), unlock: .init(9))
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.now = try lived.date(8, 0, 0) + 1
    lived.send(.skipDaytimeToday(study))
    lived.now -= 2
    lived.ask(nil)
    lived.use(to: try lived.date(8, 15, 30))
    #expect(!lived.isShut)
  }

  /// The restart hides how far it went back. What was on opens, and the next locks come.
  @Test(arguments: [2.0, 30, 240]) func anUnknownJump(hours: Double) throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.now += 240 * 3600
    lived.ask(nil)
    use(lived, to: try lived.date(18, 1))
    #expect(lived.isShut)
    lived.phone.ticks = Ticks(boot: "2", seconds: 5)
    lived.now -= hours * 3600
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    let day = Calendar.current.dateComponents(in: lived.calendar.timeZone, from: lived.now).day ?? 0
    let next = try lived.date(day + 1, 23, 30)
    use(lived, to: next)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Ahead and back twice, with a night on at each step.
  @Test func twice() throws {
    let lived = try Lived.setUp()
    lived.phone.ticks = Ticks(boot: "1", seconds: 0)
    use(lived, to: try lived.date(8, 1))
    #expect(lived.isShut)
    for _ in 0..<2 {
      for days in [5.0, -5] {
        lived.now += days * 86_400
        lived.ask(nil)
        #expect(lived.isShut && lived.broken() == nil)
      }
    }
    #expect(try lived.status.span?.unlock == lived.date(8, 7))
    use(lived, to: try lived.date(8, 12))
    #expect(!lived.isShut && lived.book.nights.map(\.night) == [.dec(7)])
    use(lived, to: try lived.date(8, 23, 30))
    #expect(lived.isShut)
  }
}
