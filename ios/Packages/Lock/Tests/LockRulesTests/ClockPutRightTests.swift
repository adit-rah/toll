import Foundation
import Promises
import Testing

@testable import LockRules

/// The clock runs days ahead, someone uses the phone there, and it's put right. Nothing waits for that
/// wrong date: the next lock is the one they'd expect.
struct ClockPutRightTests {
  static let study = DaytimeLock(
    id: UUID(), name: "", weekdays: Set(1...7), from: .init(15), to: .init(16))
  enum Done: CaseIterable {
    case nothing, nights, urgent, imUp, skip, later, early, planned, skipDaytime, setUp, pauseEnds
  }

  /// The phone's own seconds go on too.
  func use(_ lived: Lived, to date: Date) {
    while lived.now < date {
      lived.phone.ticks?.seconds += 60
      lived.use(to: lived.now + 60)
    }
  }

  /// At 2 pm on the 7th the clock says `ahead` days later. They do that, and at 2:30 pm it's right again.
  func putRight(_ done: Done, ahead: Int, knowsSeconds: Bool) throws -> Lived {
    let lived = done == .setUp ? Lived() : try Lived.setUp()
    try lived.go(7, 14)
    func pass(to date: Date) { use(lived, to: date) }
    if knowsSeconds { lived.phone.ticks = Ticks(boot: "1", seconds: 0) }
    if done != .setUp { lived.send(.saveDaytime(Self.study)) }
    lived.now += Double(ahead) * 86_400
    if done == .setUp {
      lived.begin()
      lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
      lived.send(.saveDaytime(Self.study))
    }
    lived.ask(nil)
    let day = 7 + ahead
    switch done {
    case .nothing, .setUp: break
    case .nights: pass(to: try lived.date(day + 1, 17))
    case .urgent:
      pass(to: try lived.date(day + 1, 1))
      lived.send(.unlock(.fiveMinutes))
      pass(to: try lived.date(day + 1, 1, 3))
      #expect(!lived.isShut)
    case .imUp:
      pass(to: try lived.date(day + 1, 6, 30))
      #expect(lived.send(.imUp)?.refusal == nil)
    case .skip: lived.send(.skipTonight)
    case .later: lived.send(.lockLater(try lived.date(day, 23, 50)))
    case .early:
      pass(to: try lived.date(day, 20))
      lived.send(.lockNow(from: .app))
      pass(to: try lived.date(day, 21))
    case .planned:
      lived.send(
        .tonight(Span(lock: try lived.date(day, 22), unlock: try lived.date(day + 1, 6))))
    case .skipDaytime: lived.send(.skipDaytimeToday(Self.study.id))
    case .pauseEnds:
      lived.send(.pause(.chosen, until: lived.now + 3600))
      pass(to: lived.now + 7200)
    }
    lived.now = try lived.date(7, 14, 30)
    lived.phone.ticks?.seconds += 60
    lived.ask(nil)
    #expect(lived.broken() == nil)
    return lived
  }

  @Test(arguments: Done.allCases, [2, 10]) func theNextLocksCome(done: Done, ahead: Int) throws {
    for knowsSeconds in [false, true] {
      let lived = try putRight(done, ahead: ahead, knowsSeconds: knowsSeconds)
      let now = "\(done) \(ahead) \(knowsSeconds)"
      // A lock that was on may go on for as long as it had left.
      if !lived.book.isAnythingOn {
        #expect(try lived.status.span?.lock == lived.date(7, 23, 10), "\(now)")
      }
      use(lived, to: try lived.date(8, 15, 30))
      #expect(lived.isShut, "\(now): no daytime lock")
      use(lived, to: try lived.date(9, 1))
      #expect(lived.isShut && lived.broken() == nil, "\(now): no lock")
      use(lived, to: try lived.date(10, 12))
      let told = lived.book.nights
      #expect(told.last?.night == .dec(9) && told.last?.locked == true, "\(now): \(told)")
      #expect(told.map(\.night) == Set(told.map(\.night)).sorted(), "\(now)")
      #expect(told.allSatisfy { $0.night <= .dec(9) }, "\(now)")
    }
  }

  /// As long as they chose, from now.
  @Test func aPauseIsAsLongAsItWas() throws {
    let lived = try Lived.setUp()
    lived.now += 10 * 86_400
    lived.send(.pause(.chosen, until: try lived.date(20, 9)))
    lived.now -= 10 * 86_400
    lived.ask(nil)
    #expect(lived.status.state == .paused(.chosen, until: try lived.date(10, 9)))
    lived.use(to: try lived.date(9, 1))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(11, 1))
    #expect(lived.isShut)
  }

  /// Chosen a moment ago, and the phone sets its clock back a little.
  @Test(arguments: [2.0, 600]) func aSmallStepKeepsWhatTheyChose(back: Double) throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(Self.study))
    try lived.go(7, 14, 20)
    lived.send(.skipTonight)
    lived.send(.skipDaytimeToday(Self.study.id))
    lived.now -= back
    lived.ask(nil)
    #expect(lived.status.state == .skipped)
    lived.use(to: try lived.date(8, 14))
    #expect(!lived.isShut && lived.book.nights.last?.whyNotDue == .skipped)
    lived.use(to: try lived.date(8, 15, 30))
    #expect(lived.isShut)
  }

  enum Used: CaseIterable { case skip, later, pause, skipDaytime, letGo }

  /// Chosen before the clock ran ahead, and used up there. It's put right before the lock it was about.
  @Test(arguments: Used.allCases, [1, 5]) func whatWasUsedUpComesBack(used: Used, ahead: Int) throws
  {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(Self.study))
    if used == .letGo {
      lived.use(to: try lived.date(7, 22))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(21), unlock: .init(7)))))
    }
    switch used {
    case .skip: lived.send(.skipTonight)
    case .later: lived.send(.lockLater(try lived.date(8, 0, 40)))
    case .pause: lived.send(.pause(.chosen, until: try lived.date(8, 9)))
    case .skipDaytime: lived.send(.skipDaytimeToday(Self.study.id))
    case .letGo: break
    }
    let real = lived.now
    lived.now += Double(ahead) * 86_400
    lived.ask(nil)
    lived.use(to: lived.now + 86_400)
    lived.now = real + 600
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    if used == .skipDaytime {
      lived.use(to: try lived.date(7, 15, 30))
      #expect(!lived.isShut)
    }
    lived.use(to: try lived.date(8, 0, 30))
    #expect(lived.isShut == (used == .skipDaytime))
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut == (used == .skipDaytime || used == .later))
    lived.use(to: try lived.date(9, 1))
    #expect(lived.isShut && lived.broken() == nil)
    let why = lived.book.nights.first { $0.night == .dec(7) }?.whyNotDue
    #expect(
      why
        == (used == .skip ? .skipped : used == .pause ? .paused : used == .letGo ? .notSetUp : nil))
  }

  /// The unlocks they used there are used, and next week has all of them.
  @Test func usedUnlocksComeBackNextWeek() throws {
    let lived = try Lived.setUp()
    lived.send(.setRules(NightRules(unlocksAWeek: 3)))
    lived.now += 21 * 86_400
    lived.ask(nil)
    lived.use(to: try lived.date(29, 1))
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: try lived.date(29, 8))
    #expect(lived.status.unlocksLeft == 2)
    lived.now = try lived.date(8, 14)
    lived.ask(nil)
    #expect(lived.status.unlocksLeft == 2)
    lived.use(to: try lived.date(14, 13))
    #expect(lived.status.unlocksLeft == 3)
  }
}
