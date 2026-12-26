import Foundation
import PlanEngine
import Promises
import StandIns
import Synchronization

/// Keeps the hours and writes down every command. It moves nothing by itself.
final class SimpleLock: LockPart {
  private let kept = Mutex<(usual: UsualHours?, sent: [LockCommand])>((nil, []))
  private let calendar: @Sendable () -> Calendar

  init(_ calendar: @escaping @Sendable () -> Calendar) { self.calendar = calendar }

  var sent: [LockCommand] { kept.withLock { $0.sent } }

  func status(at now: Date) -> LockStatus {
    let calendar = calendar()
    let night = Night(containing: now, in: calendar)
    let span = usual()?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
    return LockStatus(.open, span: span, apps: 6, unlocksLeft: 3, version: 1)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    kept.withLock {
      if case .setUsual(let hours) = command { $0.usual = hours }
      $0.sent.append(command)
    }
    return .done(status(at: now))
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { kept.withLock { $0.usual } }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

final class MemoryStore: PlanStore {
  private let kept = Mutex<PlanStored>(.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// Where the phone is.
final class Zone: Sendable {
  private let kept = Mutex(People.losesTrack.timeZone)
  var name: String {
    get { kept.withLock { $0 } }
    set { kept.withLock { $0 = newValue } }
  }
}

/// The person in the pictures with the real plan, on a phone whose clock can be moved.
final class Traveller {
  private let zone = Zone()
  let lock: SimpleLock
  let planner: Planner
  var own = OwnState()
  var now = Date.distantPast

  var calendar: Calendar { Self.calendar(zone.name) }

  private static func calendar(_ zone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    return calendar
  }

  /// `start` is a day in Toronto. They've agreed to the plan two weeks before it.
  init(start: Night) async {
    let calendar: @Sendable () -> Calendar = { [zone] in Self.calendar(zone.name) }
    lock = SimpleLock(calendar)
    planner = Planner(store: MemoryStore(), lock: lock, calendar: calendar)
    let home = self.calendar
    let began = start.adding(-14, in: home)
    at(began, 13)
    let nights = (1...28).compactMap { back -> SleepDay? in
      let night = began.adding(-back, in: home)
      guard let asleep = night.date(at: TimeOfDay(23, 40), in: home) else { return nil }
      return SleepDay(
        asleep: asleep, wake: asleep.addingTimeInterval(7 * 3600 + 20 * 60),
        zone: home.timeZone.identifier, from: .sleep)
    }
    planner.read(nights: nights, at: now)
    for (question, answer) in [(PlanQuestion.health, "no"), (.start, "yes")] {
      _ = await planner.send(.told(question: question.rawValue, answers: [answer]), at: now)
    }
    at(start, 13)
    _ = planner.facts(at: now)
  }

  func at(_ night: Night, _ hour: Int, _ minute: Int = 0) {
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    (parts.hour, parts.minute) = (hour, minute)
    now = calendar.date(from: parts) ?? now
  }

  func land(in zone: String) { self.zone.name = zone }

  var snapshot: Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      plan: planner.plan(at: now), situation: planner.situation(at: now),
      facts: planner.facts(at: now), sky: .toronto, own: own)
  }
}
