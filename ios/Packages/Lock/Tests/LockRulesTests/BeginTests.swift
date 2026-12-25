import Foundation
import Promises
import Testing

@testable import LockRules

/// Someone had the lock before this one.
struct BeginTests {
  static let old = ["w.2230-0700", "s.0701-0901", "t.1201-1216", "door", "hold", "sleep.1"]
  let study = UUID()

  /// The new version has just arrived, and the old lock's shield and timers are there.
  func updated(_ day: Int, _ hour: Int, _ minute: Int = 0, isShut: Bool) throws -> Lived {
    let lived = Lived()
    try lived.go(day, hour, minute)
    lived.phone.saved = .earlier
    lived.phone.oldShut = isShut
    for name in Self.old {
      let hours = LockTimer.Hours.daily(from: .init(3), to: .init(4))
      lived.phone.timers[name] = .init(timer: LockTimer(name: name, hours: hours), since: lived.now)
    }
    return lived
  }

  var start: LockStart {
    LockStart(
      .init(
        usual: UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7))),
        apps: AppChoice(data: Data([1]), count: 6)))
  }

  func during(_ lived: Lived) throws -> LockStart {
    var start = start
    let span = Span(lock: try lived.date(7, 22, 30), unlock: try lived.date(8, 7))
    start.night = .init(night: .dec(7), span: span)
    return start
  }

  @Test(arguments: [LockWake.timer("w.2230-0700", isStart: false), .tap, .place])
  func wokenBeforeTheAppIsOpenedItLetsGo(wake: LockWake) throws {
    let lived = try updated(8, 1, isShut: true)
    let mine = LockBook.retry(at: lived.now, in: lived.calendar)
    lived.phone.timers[mine.name] = .init(timer: mine, since: lived.now)
    lived.ask(nil, wake)
    #expect(!lived.isShut && lived.phone.timers.keys.sorted() == [mine.name])
    #expect(lived.phone.saved == .earlier)
  }

  @Test func openedInTheNightItLocksToTheSameEnd() throws {
    let lived = try updated(8, 1, isShut: false)
    lived.run.begin(with: try during(lived), id: UUID(), at: lived.now)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut)
  }

  @Test func openedInTheDayItStartsAtTheNextLock() throws {
    let lived = try updated(8, 15, isShut: false)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && !lived.phone.timers.keys.contains { Self.old.contains($0) })
    lived.use(to: try lived.date(8, 22, 29))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut && lived.book.nights.isEmpty)
  }

  /// Their free time ran out, or the lock was off. An update never starts locking anyone's apps.
  @Test func whoeverWasntLockedArrivesPaused() throws {
    let lived = try updated(8, 1, isShut: false)
    var start = start
    start.paused = .init(from: lived.now, until: nil)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && lived.status.state == .paused(.chosen, until: nil))
    lived.use(to: try lived.date(8, 23, 30))
    #expect(!lived.isShut)
    lived.send(.resume)
    #expect(lived.isShut && lived.broken() == nil)
  }

  @Test func stoppedHalfwayTheNextOpeningFinishes() throws {
    for steps in 0..<60 {
      let lived = try updated(8, 1, isShut: true)
      let start = try during(lived)
      lived.phone.steps = steps
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
      lived.phone.steps = nil
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      #expect(lived.isShut && !lived.phone.oldShut && lived.broken() == nil, "\(steps) steps")
      #expect(!lived.phone.timers.keys.contains { Self.old.contains($0) }, "\(steps) steps")
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }

  @Test func theRestComesAcross() throws {
    let lived = try updated(8, 1, isShut: true)
    var start = try during(lived)
    let games = AppChoice(data: Data([2]), count: 2)
    let days = (0..<5).map { hour in
      DaytimeLock(
        id: hour == 4 ? study : UUID(), name: "Study", weekdays: Set(1...7), from: .init(9 + hour),
        to: .init(10 + hour))
    }
    start.chosen.daytime = days
    start.chosen.daytimeApps = [study: games]
    start.counted = [lived.now, lived.now]
    start.opened = .init(from: lived.now - 60, until: lived.now + 540)
    var later = start.chosen
    later.usual = UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
    later.daytime[4].name = "Reading"
    start.later = later
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && lived.status.unlocksLeft == 1)
    #expect(lived.status.waiting == .newTimes && lived.book.ownApps(of: study) == games)
    // There's room for 3 kinds of daytime hours. The others are there, turned off.
    #expect(lived.book.daytime.count == 5 && lived.book.daytime.filter(\.on).count == 3)
    lived.use(to: lived.now + 540)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(8, 7))
    #expect(lived.book.daytime.last?.name == "Reading")
    #expect(lived.book.daytime.filter(\.on).count == 3)
    #expect(lived.book.usual?.byWeekday[2]?.lock == .init(23))
  }
}
