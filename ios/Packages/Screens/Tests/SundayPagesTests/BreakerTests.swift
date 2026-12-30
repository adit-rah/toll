import Foundation
import Pages
import PlanEngine
import Promises
import StandIns
import Testing
import Words

@testable import SundayPages

/// The pages over the real plan and the stand-in lock, which keeps the real one's word. The plan's
/// file can be read again by a new plan, as after a restart. Day 0 is Sunday 3 January 2027.
private final class World {
  let calendar = People.losesTrack.calendar
  let store = TestStore()
  let lock: StandInLock
  var planner: Planner
  var own = OwnState()
  var now = Date.distantPast
  var page = PageID.sunday

  init() async {
    lock = StandInLock(People.losesTrack)
    let records = (0..<60).map {
      NightRecord(
        night: Night(year: 2027, month: 1, day: 3).adding($0, in: People.losesTrack.calendar),
        planned: nil, start: .onTime, end: .onTime, version: 1)
    }
    recordsByDay = records
    let held = calendar
    planner = Planner(store: store, lock: lock, calendar: { held })
    at(0, 13)
    planner.read(nights: (-28..<0).map { sleep($0) }, at: now)
    await tell(.health, "no")
    await tell(.start, "yes")
    at(6, 13)
    planner.read(nights: (-28..<6).map { sleep($0) }, at: now)
  }

  private var recordsByDay: [NightRecord] = []

  func night(_ day: Int) -> Night { Night(year: 2027, month: 1, day: 3).adding(day, in: calendar) }

  private func sleep(_ day: Int) -> SleepDay {
    at(day, 23, 40)
    return SleepDay(
      asleep: now, wake: now.addingTimeInterval(6 * 3600 + 20 * 60),
      zone: People.losesTrack.timeZone, from: .sleep)
  }

  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    let night = night(day)
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    (parts.hour, parts.minute) = (hour, minute)
    now = calendar.date(from: parts) ?? now
  }

  func restart() {
    let held = calendar
    planner = Planner(store: store, lock: AlsoRecords(lock, records), calendar: { held })
  }

  /// Start again on the lock that has the nights written down.
  func ready() { restart() }

  private var records: [NightRecord] {
    recordsByDay.filter { $0.night < Night(containing: now, in: calendar) }
  }

  func tell(_ question: PlanQuestion, _ answer: String) async {
    _ = await planner.send(.told(question: question.rawValue, answers: [answer]), at: now)
  }

  var snapshot: Snapshot {
    var facts = planner.facts(at: now)
    facts[.planAsks] = Fact(planner.questions(at: now), source: .told, asOf: now)
    let past = (-28..<60).map { night($0) }.filter { $0 < Night(containing: now, in: calendar) }
      .map { day in PastNight(day, records.first { $0.night == day }) }
    return Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(), past: past,
      plan: planner.plan(at: now),
      tonight: planner.tonight(Night(containing: now, in: calendar)),
      offer: planner.offer(at: now), holdingStill: planner.holdingStill(at: now),
      planHistory: planner.history(), situation: planner.situation(at: now), facts: facts,
      sky: .toronto, own: own)
  }

  var drawn: Page { Sunday.page(page, Sunday.State(), snapshot) }

  func put(_ input: PageInput) async {
    var state = Sunday.State()
    for step in Sunday.tap(input, on: page, &state, snapshot) {
      switch step {
      case .send(.plan(let command)): _ = await planner.send(command, at: now)
      case .send(.own(let command)): _ = own.keepSunday(command)
      case .go(let next): if Sunday.pages.contains(next) { page = next }
      default: break
      }
    }
  }

  /// The second Sunday, at noon or later.
  func secondSunday(_ hour: Int = 12, _ minute: Int = 0, day: Int = 14) async {
    at(day - 7, 12)
    await tell(.reviewed, "")
    at(day, hour, minute)
    page = .sunday
    ready()
  }

  func sayAwake(_ answer: String) async {
    page = .sunday
    await put(.tap("next"))
    await put(.choose("awake", answer))
  }

  var lockDay: Night? {
    lock.status(at: now).span.map { Night(containing: $0.lock, in: calendar) }
  }
}

/// The stand-in's lock with the nights written down as they pass.
private struct AlsoRecords: LockPart {
  let inner: StandInLock
  let written: [NightRecord]
  init(_ inner: StandInLock, _ written: [NightRecord]) {
    (self.inner, self.written) = (inner, written)
  }
  func status(at now: Date) -> LockStatus { inner.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    inner.would(command, at: now)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await inner.send(command, at: now)
  }
  func nights() -> [NightRecord] { written }
  func usual() -> UsualHours? { inner.usual() }
  func rules() -> NightRules { inner.rules() }
  func daytime() -> [DaytimeLock] { inner.daytime() }
  func places() -> [SavedPlace] { inner.places() }
}

@Suite struct SundayBreakerTests {
  private let earlier = "Lock apps 15 minutes earlier?"

  @Test func oneYesStillHoldsAfterTheAppRestarts() async {
    let world = await World()
    await world.secondSunday()
    await world.sayAwake("yes")
    world.restart()
    world.page = .sundayNext
    #expect(!world.drawn.everything.contains(earlier))
  }

  @Test func twoYesesStopEarlierNightsAlsoWithARestartBetween() async {
    let world = await World()
    await world.secondSunday()
    await world.sayAwake("yes")
    await world.secondSunday(day: 21)
    await world.sayAwake("yes")
    #expect(world.drawn.everything.contains("Just the lock"))
    await world.secondSunday(day: 49)
    world.page = .sundayNext
    #expect(!world.drawn.everything.contains(earlier))
  }

  /// Tonight's lock is 11:00 (check below), the new one 10:45, and it's 10:50.
  @Test func fromTonightIsNotSaidOfATimeThatHasPassed() async {
    let world = await World()
    await world.secondSunday()
    let lock = world.lock.usual()?.byWeekday[1]?.lock ?? TimeOfDay(0)
    let between = lock.adding(-10)
    await world.secondSunday(between.hour, between.minute)
    await world.sayAwake("no")
    let page = world.drawn
    #expect(page.everything.contains(earlier))
    let said = page.everything.contains("From tonight")
    await world.put(.choose("change", "yes"))
    // What was said, and whether anything still locks tonight.
    #expect(!said || world.lockDay == Night(containing: world.now, in: world.calendar))
  }

  @Test func fromTonightIsNotSaidWhenTonightIsSkipped() async {
    let world = await World()
    await world.secondSunday()
    _ = await world.lock.send(.skipTonight, at: world.now)
    #expect(world.lock.status(at: world.now).state == .skipped)
    await world.sayAwake("yes")
    world.page = .sundayDone
    #expect(!world.drawn.everything.contains { $0.contains("from tonight") })
  }

  /// Monday at 7:05 am. The night is still Sunday's, and the next lock is this evening's.
  @Test func inTheMorningTheComingEveningIsTonight() async {
    let world = await World()
    await world.secondSunday(7, 5, day: 15)
    await world.sayAwake("yes")
    world.page = .sundayDone
    #expect(world.drawn.everything.contains { $0.hasSuffix(" from tonight.") })

    _ = await world.lock.send(.skipTonight, at: world.now)
    #expect(world.lock.status(at: world.now).state == .skipped)
    #expect(world.drawn.everything.contains { $0.hasSuffix(" from tomorrow.") })
  }

  /// Day 19 is a Friday, and Fridays lock an hour later.
  @Test func theTimeSaidForTonightIsTonightsOnAWeekend() async {
    let world = await World()
    var hours = world.lock.usual() ?? UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
    for day in [6, 7] { hours.byWeekday[day]?.lock = .init(0, 30) }
    _ = await world.lock.send(.setUsual(hours), at: world.now)
    await world.secondSunday(day: 19)
    await world.sayAwake("yes")
    world.page = .sundayDone
    let tonight = world.lock.status(at: world.now).span.map { world.snapshot.timeOfDay($0.lock) }
    #expect(tonight == TimeOfDay(0, 30))
    let weeknight = world.lock.usual()?.byWeekday[1]?.lock ?? TimeOfDay(0)
    #expect(
      !world.drawn.everything.contains(
        "Apps lock at \(Format.time(weeknight).replacingOccurrences(of: "\u{a0}", with: " ")) from tonight."
      ))
  }
}
