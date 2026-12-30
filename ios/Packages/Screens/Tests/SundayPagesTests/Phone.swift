import Foundation
import Pages
import PlanEngine
import Promises
import StandIns
import Synchronization

@testable import SundayPages

final class TestLock: LockPart {
  private struct Kept {
    var usual: UsualHours?
    var records: [NightRecord] = []
    var tonight: Span?
  }
  private let kept = Mutex(Kept())
  private let calendar: Calendar

  init(_ calendar: Calendar) { self.calendar = calendar }

  /// Tonight’s lock moved, as from the home screen.
  func move(tonight span: Span) { kept.withLock { $0.tonight = span } }
  func record(_ record: NightRecord) { kept.withLock { $0.records.append(record) } }

  func status(at now: Date) -> LockStatus {
    let night = Night(containing: now, in: calendar)
    let moved = kept.withLock { $0.tonight }.flatMap {
      Night(containing: $0.lock, in: calendar) == night ? $0 : nil
    }
    let span =
      moved
      ?? usual()?.byWeekday[night.weekday(in: calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }
    return LockStatus(.open, span: span, apps: 6, unlocksLeft: 3, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .setUsual(let hours) = command { kept.withLock { $0.usual = hours } }
    return .done(status(at: now))
  }
  func nights() -> [NightRecord] { kept.withLock { $0.records } }
  func usual() -> UsualHours? { kept.withLock { $0.usual } }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

final class TestStore: PlanStore {
  private let kept = Mutex<PlanStored>(.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// The person in the pictures with the real plan answering. Day 0 is a Sunday.
final class Phone {
  let calendar = People.losesTrack.calendar
  let lock: TestLock
  let planner: Planner
  var own = OwnState()
  var now = Date.distantPast
  var page = PageID.sunday
  var opened: [PageID] = []
  var freeTime: [FreeMinutes] = []
  var asks: [PlanQuestion]?

  /// As if they had looked through the review on that day.
  func reviewed(_ day: Int) async {
    let before = now
    at(day, 12)
    await tell(.reviewed, "")
    now = before
  }

  init(health: String = "no", tracker: SleepDay.From? = .sleep) async {
    lock = TestLock(calendar)
    let held = calendar
    planner = Planner(store: TestStore(), lock: lock, calendar: { held })
    at(0, 13)
    if let tracker { planner.read(nights: (-28..<0).map { night($0, tracker) }, at: now) }
    await tell(.health, health)
    if tracker == nil {
      _ = await planner.send(
        .usualTimes(asleep: .init(23, 40), awake: .init(7), weekend: false), at: now)
    }
    await tell(.start, "yes")
    if let tracker {
      at(6, 13)
      planner.read(nights: (-28..<6).map { night($0, tracker) }, at: now)
    }
    at(7, 12)
  }

  func night(_ day: Int) -> Night {
    Night(year: 2027, month: 1, day: 3).adding(day, in: calendar)
  }

  private func night(_ day: Int, _ from: SleepDay.From) -> SleepDay {
    at(day, 23, 40)
    return SleepDay(
      asleep: now, wake: now.addingTimeInterval(6 * 3600 + 20 * 60),
      zone: People.losesTrack.timeZone, from: from)
  }

  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    let night = night(day)
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    (parts.hour, parts.minute) = (hour, minute)
    now = calendar.date(from: parts) ?? now
  }

  /// What the lock writes about nights that are over.
  func wrote(_ days: Range<Int>, _ start: NightRecord.Start = .onTime) {
    for day in days {
      lock.record(.init(night: night(day), planned: nil, start: start, end: .onTime, version: 1))
    }
  }

  private func tell(_ question: PlanQuestion, _ answer: String) async {
    _ = await planner.send(.told(question: question.rawValue, answers: [answer]), at: now)
  }

  var snapshot: Snapshot {
    var facts = planner.facts(at: now)
    facts[.planAsks] = Fact(asks ?? planner.questions(at: now), source: .told, asOf: now)
    facts[.freeMinutes] = Fact(freeTime, source: .told, asOf: now)
    let records = lock.nights()
    let past = (-28..<30).map(night).filter { day in
      day < Night(containing: now, in: calendar)
    }.map { day in PastNight(day, records.first { $0.night == day }) }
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
    var state = Sunday.start(page, snapshot)
    for step in Sunday.tap(input, on: page, &state, snapshot) {
      switch step {
      case .send(.plan(let command)): _ = await planner.send(command, at: now)
      case .send(.own(let command)): _ = own.keepSunday(command)
      case .go(let next):
        opened.append(next)
        if Sunday.pages.contains(next) { page = next }
      default: break
      }
    }
  }
}

extension Page {
  /// Every sentence on the page, as read.
  var everything: [String] { phrases(self) }
  var choiceIDs: [String] {
    parts.flatMap { part -> [String] in
      if case .choices(_, let choices, _, _) = part { choices.map(\.id) } else { [] }
    }
  }
}

private func phrases(_ value: Any) -> [String] {
  if let phrase = value as? Phrase {
    return [phrase.text.replacingOccurrences(of: "\u{a0}", with: " ")]
  }
  return Mirror(reflecting: value).children.flatMap { phrases($0.value) }
}
