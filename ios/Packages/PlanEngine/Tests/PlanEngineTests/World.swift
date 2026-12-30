import Foundation
import PlanEngineDevice
import Promises
import Synchronization

@testable import PlanEngine

/// A lock that keeps what it's told and writes down every command.
final class FakeLock: LockPart {
  struct Kept {
    var usual: UsualHours?
    var records: [NightRecord] = []
    var sent: [LockCommand] = []
    var refusing = false
    var refusesOnce: (@Sendable (LockCommand) -> Bool)?
    var calendar: Calendar?
    var tonight: Span?
    var daytime: [DaytimeLock] = []
  }
  private let kept: Mutex<Kept>

  init(_ usual: UsualHours? = nil) { kept = Mutex(Kept(usual: usual)) }

  var sent: [LockCommand] { kept.withLock { $0.sent } }
  func refuse(_ on: Bool) { kept.withLock { $0.refusing = on } }
  /// The next command that matches, and only that one.
  func refuseOnce(_ matches: @escaping @Sendable (LockCommand) -> Bool) {
    kept.withLock { $0.refusesOnce = matches }
  }
  func record(_ record: NightRecord) { kept.withLock { $0.records.append(record) } }
  /// As the lock's own page would, without asking the plan.
  func change(_ usual: UsualHours) { kept.withLock { $0.usual = usual } }

  /// So it can say what's next, as the lock does.
  func keepTime(_ calendar: Calendar) { kept.withLock { $0.calendar = calendar } }

  func status(at now: Date) -> LockStatus {
    let kept = kept.withLock { $0 }
    var next = kept.tonight.flatMap { $0.unlock > now ? $0 : nil }
    let planned = next != nil
    if let calendar = kept.calendar, next == nil {
      let today = Night(containing: now, in: calendar)
      next = (-1...7).lazy.compactMap { days -> Span? in
        let night = today.adding(days, in: calendar)
        return kept.usual?.byWeekday[night.weekday(in: calendar)].flatMap {
          night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
        }
      }.first { $0.unlock > now }
    }
    return LockStatus(
      .open, span: next, apps: 6, unlocksLeft: 3, version: 1, tonight: planned ? .planned : nil)
  }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    kept.withLock { $0.refusing }
      ? .refused(.tooManyLockTimes, status(at: now)) : .done(status(at: now))
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let status = status(at: now)
    return kept.withLock {
      if $0.refusing { return .refused(.tooManyLockTimes, status) }
      if $0.refusesOnce?(command) == true {
        $0.refusesOnce = nil
        return .refused(.tooManyLockTimes, status)
      }
      $0.sent.append(command)
      if case .setUsual(let hours) = command { $0.usual = hours }
      if case .tonight(let span) = command { $0.tonight = span }
      if command == .useUsualTonight { $0.tonight = nil }
      return .done(status)
    }
  }

  func nights() -> [NightRecord] { kept.withLock { $0.records } }
  func usual() -> UsualHours? { kept.withLock { $0.usual } }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { kept.withLock { $0.daytime } }
  func hold(_ lock: DaytimeLock) { kept.withLock { $0.daytime.append(lock) } }
  func places() -> [SavedPlace] { [] }
}

/// A file held in memory.
final class FakeStore: PlanStore {
  private let kept: Mutex<PlanStored>
  init(_ stored: PlanStored = .nothing) { kept = Mutex(stored) }
  /// Someone who has answered "none of these" to the health question, as most tests need.
  static func answered() -> FakeStore {
    FakeStore(.data(Data(#"{"answers":{"health":false}}"#.utf8)))
  }
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// One made-up person's phone: a calendar, a file, a lock and the plan.
struct World {
  var calendar: Calendar
  let store: FakeStore
  let lock: FakeLock
  let planner: Planner
  /// A Sunday.
  let first: Night

  init(
    zone: String = "America/Toronto", lock: FakeLock = FakeLock(), store: FakeStore = .answered(),
    first: Night = Night(year: 2027, month: 1, day: 3)
  ) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    self.calendar = calendar
    self.lock = lock
    self.store = store
    self.first = first
    lock.keepTime(calendar)
    let held = calendar
    planner = Planner(store: store, lock: lock, calendar: { held })
  }

  func night(_ day: Int) -> Night { first.adding(day, in: calendar) }

  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    Clock.date(day: night(day), at: .init(hour, minute), in: calendar) ?? .distantPast
  }

  /// One night's sleep, times given as clock times.
  func sleep(
    _ day: Int, _ asleep: TimeOfDay, _ wake: TimeOfDay, from: SleepDay.From = .sleep
  ) -> SleepDay {
    let start = night(day).date(at: asleep, in: calendar) ?? .distantPast
    let end = Clock.date(wake, after: start, in: calendar) ?? start
    return SleepDay(asleep: start, wake: end, zone: calendar.timeZone.identifier, from: from)
  }

  func isWeekend(_ day: Int) -> Bool { night(day).isWeekend(in: calendar) }

  /// What the lock would write about a night, at the hours it has now.
  func record(_ day: Int, held: Bool = true, unlocks: Int = 0) {
    let night = night(day)
    guard let hours = lock.usual()?.byWeekday[night.weekday(in: calendar)],
      let span = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
    else { return }
    lock.record(
      .init(
        night: night, planned: span, start: held ? .onTime : .never, end: .onTime,
        unlocks: unlocks, version: 1))
  }

  @discardableResult
  func tell(_ question: PlanQuestion, _ values: String..., at now: Date) async -> PlanAnswer {
    await planner.send(.told(question: question.rawValue, answers: values), at: now)
  }

  /// The setup of someone with 4 weeks of the same nights, up to the lock being set.
  func setUp(
    asleep: TimeOfDay = .init(0, 40), wake: TimeOfDay = .init(7), keepsUp: [KeepsUp] = [],
    from: SleepDay.From = .sleep
  ) async -> [SleepDay] {
    let nights = (-28..<0).map { sleep($0, asleep, wake, from: from) }
    let now = at(0, 13)
    planner.read(nights: nights, at: now)
    _ = await planner.send(
      .told(question: PlanQuestion.keepsUp.rawValue, answers: keepsUp.map(\.rawValue)), at: now)
    await tell(.start, "yes", at: now)
    return nights
  }

  var lockTime: TimeOfDay? { lock.usual()?.byWeekday[1]?.lock }
}
