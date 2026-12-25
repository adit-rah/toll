import Foundation
import Promises
import Testing

@testable import LockRules

/// Pauses, new times, places, daytime locks and flights.
struct LastingTests {
  let study = UUID()

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay, id: UUID? = nil, place: UUID? = nil)
    -> DaytimeLock
  {
    DaytimeLock(
      id: id ?? study, name: "Study", weekdays: Set(1...7), from: from, to: to, place: place)
  }

  @Test func aPauseWhileLockedStartsInTheMorning() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    let answer = lived.send(.pause(.ill, until: nil))
    #expect(answer?.isFromMorning == true)
    #expect(lived.isShut && lived.status.waiting == .pause(.ill, until: nil))
    #expect(lived.send(.unlock(.urgent))?.refusal == nil)
    try lived.pickUp(8, 9)
    #expect(lived.status.state == .paused(.ill, until: nil))
    try lived.pickUp(10, 9)
    #expect(lived.book.nights.suffix(2).allSatisfy { $0.whyNotDue == .ill })
    lived.use(to: try lived.date(11, 1))
    #expect(!lived.isShut)
    lived.send(.resume)
    #expect(lived.isShut)
    try lived.pickUp(11, 9)
    #expect(lived.book.nights.last?.start == .onTime)
  }

  @Test func aPauseEndsByItself() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.away, until: try lived.date(9, 2)))
    lived.use(to: try lived.date(9, 1, 59))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(9, 2))
    #expect(lived.isShut)
    try lived.pickUp(9, 9)
    #expect(lived.book.nights.last?.start == .onTime)
    #expect(lived.send(.pause(.away, until: lived.now - 5))?.refusal == .tooLate)
  }

  @Test func lockNowDuringAPauseIsForTonight() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: nil))
    try lived.go(7, 22)
    #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
    #expect(lived.isShut)
    lived.hear()
    try lived.pickUp(8, 7)
    #expect(!lived.isShut && lived.status.state == .paused(.chosen, until: nil))
    lived.use(to: try lived.date(8, 23, 30))
    #expect(!lived.isShut)
  }

  @Test func newTimesWhileLockedStartTomorrow() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    let hours = UsualHours(every: .init(lock: .init(22), unlock: .init(9)))
    #expect(lived.send(.setUsual(hours))?.isFromMorning == true)
    #expect(lived.status.waiting == .newTimes)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 8))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22))
    #expect(lived.isShut)
  }

  @Test func newAppsAndRulesWhileLockedStartTomorrow() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    #expect(lived.ask(.choose(AppChoice()))?.isFromMorning == true)
    #expect(lived.send(.setRules(NightRules(unlocksAWeek: nil)))?.isFromMorning == true)
    #expect(lived.isShut && lived.status.unlocksLeft == 3 && lived.status.apps == 6)
    try lived.pickUp(8, 8)
    #expect(lived.status.unlocksLeft == nil && lived.status.apps == 0)
  }

  @Test func newTimesThatIncludeNowLockAtOnce() throws {
    let lived = try Lived.setUp()
    try lived.go(7, 22, 30)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(7)))))
    #expect(lived.isShut)
  }

  @Test func atMostThreeKindsOfHours() throws {
    let lived = try Lived.setUp()
    var hours = UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
    for day in 1...3 { hours.byWeekday[day] = .init(lock: .init(22, day), unlock: .init(7)) }
    #expect(lived.send(.setUsual(hours))?.refusal == .tooManyLockTimes)
    for hour in 9...11 {
      #expect(
        lived.send(.saveDaytime(daytime(.init(hour), .init(hour + 1), id: UUID())))?.refusal == nil)
    }
    #expect(
      lived.send(.saveDaytime(daytime(.init(15), .init(16), id: UUID())))?.refusal
        == .tooManyLockTimes)
    #expect(
      lived.send(.saveDaytime(daytime(.init(15), .init(15, 10))))?.refusal == .timerRefused)
  }

  // MARK: Daytime

  @Test func aDaytimeLock() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(9), .init(12, 30))))
    lived.use(to: try lived.date(8, 9))
    #expect(lived.isShut && lived.status.daytime.map(\.name) == ["Study"])
    #expect(lived.send(.deleteDaytime(study))?.isFromMorning == true)
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut && lived.status.unlocksLeft == 2)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 12, 30))
    #expect(!lived.isShut && lived.book.daytime.isEmpty)
  }

  @Test func skippedToday() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.skipDaytimeToday(study))
    lived.use(to: try lived.date(7, 16, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 15))
    #expect(lived.isShut)
  }

  @Test func theNightAndADaytimeLockTogether() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(6), .init(8))))
    lived.use(to: try lived.date(8, 6, 30))
    #expect(lived.status.span?.unlock == (try lived.date(8, 8)))
    #expect(lived.send(.imUp)?.refusal == nil)
    #expect(lived.isShut)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 8))
    #expect(!lived.isShut)
  }

  // MARK: Places

  @Test func onlyAtHome() throws {
    let lived = try Lived.setUp()
    let home = SavedPlace(
      id: UUID(), name: "Home", latitude: 1, longitude: 1, meters: 100, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(onlyAtHome: true)))
    try lived.go(7, 20)
    lived.phone.places = [home.id: false]
    lived.ask(nil, .place)
    lived.phone.places = [:]
    lived.use(to: try lived.date(7, 23, 30))
    #expect(!lived.isShut && lived.status.state == .away)

    lived.phone.places = [home.id: true]
    lived.ask(nil, .place)
    #expect(lived.isShut)
    lived.phone.places = [home.id: false]
    lived.ask(nil, .place)
    #expect(!lived.isShut && lived.status.state == .away)
    lived.phone.places = [:]
    try lived.pickUp(8, 8)

    // Nothing heard for over a day, or never: it locks, as on any night.
    try lived.go(9, 0, 30)
    lived.hear()
    #expect(lived.isShut)
    try lived.pickUp(9, 8)
    try lived.go(9, 22)
    lived.phone.places = [home.id: false]
    #expect(lived.send(.lockNow(from: .app))?.refusal == nil)
    #expect(lived.isShut)
  }

  @Test func aHomeNobodyHeardFromLocks() throws {
    let lived = try Lived.setUp()
    lived.send(
      .savePlace(
        SavedPlace(id: UUID(), name: "", latitude: 1, longitude: 1, meters: 9, isHome: true)))
    lived.send(.setRules(NightRules(onlyAtHome: true)))
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
  }

  // MARK: Flights and clocks

  @Test func aFlightKeepsTheRealEnd() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 30))
    let end = try lived.date(8, 7)
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    lived.ask(nil)
    #expect(lived.status.span?.unlock == end)
    lived.use(to: end - 60)
    #expect(lived.isShut)
    lived.use(to: end)
    #expect(!lived.isShut)
    lived.use(to: end + 7200)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 23, 10))
    #expect(lived.isShut)
  }

  @Test func aChosenNightMovesWithThePhone() throws {
    let lived = try Lived.setUp()
    lived.send(
      .tonight(Span(lock: try lived.date(7, 23, 40), unlock: try lived.date(8, 6, 20))))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    lived.ask(nil)
    #expect(lived.status.span?.lock == (try lived.date(7, 23, 40)))
    lived.use(to: try lived.date(7, 23, 39))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(7, 23, 40))
    #expect(lived.isShut)
    #expect(lived.broken() == nil)
  }

  @Test func theSameEveningTwice() throws {
    let lived = try Lived.setUp(zone: "Asia/Tokyo")
    lived.use(to: try lived.date(8, 7))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    lived.ask(nil)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
  }

  @Test(arguments: [28_800.0, -18_000.0])
  func settingTheClockChangesNothing(by hours: Double) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.ticks = Ticks(boot: "a", seconds: 0)
    let start = lived.now
    lived.ask(nil)
    lived.phone.ticks?.seconds += 60
    lived.now += 60 + hours
    lived.hear()
    lived.ask(nil)
    #expect(lived.isShut)
    lived.phone.ticks?.seconds += 6 * 3600 - 120
    lived.now = start + hours + 6 * 3600 - 60
    lived.ask(nil)
    #expect(lived.isShut)
    lived.phone.ticks?.seconds += 60
    lived.now += 60
    lived.ask(nil)
    #expect(!lived.isShut)
  }

  /// iPhone's own timers follow the clock that was set. One of ours is set for the real end.
  @Test func aClockSetBackStillWakesAtTheRealEnd() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.ticks = Ticks(boot: "a", seconds: 0)
    lived.ask(nil)
    lived.now -= 5 * 3600
    lived.ask(nil)
    #expect(lived.isShut)
    lived.phone.ticks = nil
    lived.use(to: try lived.date(8, 1, 59))
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 2))
    #expect(!lived.isShut)
  }

  /// The phone restarts and its clock is earlier than it was. Nobody can tell how long is left.
  @Test func aRestartWithAnEarlierClockOpens() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.ticks = Ticks(boot: "a", seconds: 0)
    lived.ask(nil)
    lived.phone.ticks = Ticks(boot: "b", seconds: 0)
    try lived.go(7, 23, 30)
    lived.ask(nil)
    #expect(!lived.isShut && lived.book.faults.last?.kind == .clockMoved)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
    lived.phone.ticks = nil
    lived.use(to: try lived.date(8, 23, 10))
    #expect(lived.isShut)
  }

  /// Its hours, its place in the week and the time zone all go while it's on: it still ends when it
  /// said, by a timer.
  @Test func aLockOutlastsItsReason() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(9), .init(12))))
    lived.use(to: try lived.date(8, 9, 30))
    let end = try lived.date(8, 12)
    lived.send(.saveDaytime(daytime(.init(15), .init(18))))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(4), unlock: .init(8)))))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    lived.ask(nil)
    #expect(lived.broken() == nil && lived.isShut)
    #expect(lived.phone.timers.values.contains { $0.timer.frees(end, in: lived.calendar) })
    lived.skip(to: end + 60)
    lived.hear()
    #expect(!lived.isShut)
  }

  /// A restart hides how far the clock moved. Set back past the start, nobody knows the end: open.
  @Test func aClockSetBackBeforeTheLockOpens() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    try lived.go(7, 12)
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
  }
}
