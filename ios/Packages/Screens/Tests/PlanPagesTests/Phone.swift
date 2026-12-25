import Foundation
import PlanEngine
import Promises
import StandIns
import Synchronization

@testable import PlanPages

/// A lock with no times until the plan gives it some, and no apps to read.
final class TestLock: LockPart {
  private let kept = Mutex<(usual: UsualHours?, state: LockState?)>((nil, nil))
  private let calendar: Calendar

  init(_ calendar: Calendar) { self.calendar = calendar }

  func pretend(_ state: LockState?) { kept.withLock { $0.state = state } }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.readOnly, status(at: now))
  }
  func status(at now: Date) -> LockStatus {
    let (usual, state) = kept.withLock { $0 }
    let night = Night(containing: now, in: calendar)
    let span = usual?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
    return LockStatus(state ?? .open, span: span, apps: 6, unlocksLeft: 3, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .setUsual(let hours) = command { kept.withLock { $0.usual = hours } }
    return .done(status(at: now))
  }
  func nights() -> [NightRecord] { [] }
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

/// One of the twelve with the real plan on their phone, set up as their answers say.
final class Phone {
  let person: Person
  let calendar: Calendar
  let lock: RealLock
  let store = TestStore()
  let planner: Planner
  var allowed: [SystemQuestion: Bool] = [:]
  var now = Date.distantPast
  var state = YourPlan.State()
  var page = PageID.yourPlan
  /// A Sunday.
  let first = Night(year: 2027, month: 1, day: 3)

  init(_ person: Person, health: String = "no", keepsUp: [KeepsUp]? = nil) async {
    self.person = person
    calendar = person.calendar
    lock = RealLock(person.calendar, at: Date(timeIntervalSince1970: 1_798_900_000))
    let held = person.calendar
    planner = Planner(store: store, lock: lock, calendar: { held })
    at(0, 13)
    if person.from != .typed {
      let from: SleepDay.From = if case .steps = person.from { .steps } else { .sleep }
      planner.read(nights: (-28..<0).map { night($0, from: from) }, at: now)
    }
    await tell(.health, [health])
    await tell(.keepsUp, (keepsUp?.map(\.rawValue) ?? person.keepsUp.map(\.rawValue)).sorted())
    if person.drinksCoffeeLate { await tell(.coffee, ["moreAfterLunch"]) }
    if person.needsAnAlarm { await tell(.wakes, ["alarm"]) }
    if person.from == .typed {
      _ = await planner.send(
        .usualTimes(asleep: person.asleep, awake: person.awake, weekend: false), at: now)
    }
    for situation in [Situation.newBaby, .shifts, .troubleSleeping, .justTheLock]
    where person.situation.contains(situation) {
      _ = await planner.send(.set(situation, true), at: now)
    }
    await tell(.start, ["yes"])
  }

  private func night(_ day: Int, from: SleepDay.From) -> SleepDay {
    let night = first.adding(day, in: calendar)
    let later = night.isWeekend(in: calendar) ? person.weekendLater : 0
    let start = night.date(at: person.asleep.adding(later), in: calendar) ?? now
    var end = night.date(at: person.awake.adding(later), in: calendar) ?? now
    if end <= start { end += 86_400 }
    return SleepDay(asleep: start, wake: end, zone: person.timeZone, from: from)
  }

  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    let night = first.adding(day, in: calendar)
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    (parts.hour, parts.minute) = (hour, minute)
    now = calendar.date(from: parts) ?? now
  }

  func tell(_ question: PlanQuestion, _ answers: [String]) async {
    _ = await planner.send(.told(question: question.rawValue, answers: answers), at: now)
  }

  var own = OwnState()

  var snapshot: Snapshot {
    let night = Night(containing: now, in: calendar)
    return Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      plan: planner.plan(at: now), tonight: planner.tonight(night), offer: planner.offer(at: now),
      planHistory: planner.history(), situation: planner.situation(at: now),
      facts: planner.facts(at: now), sky: .toronto, allowed: allowed, own: own)
  }

  var drawn: Page { YourPlan.page(page, state, snapshot) }

  func open(_ id: PageID) {
    page = id
    state = YourPlan.start(id, snapshot)
  }

  /// Taps, and carries out what comes back as the app would.
  func put(_ input: PageInput) async {
    let steps = YourPlan.tap(input, on: page, &state, snapshot)
    for step in steps {
      switch step {
      case .send(.plan(let command)): _ = await planner.send(command, at: now)
      case .send(.own(let command)): _ = own.keepTime(command)
      case .go(let next): if YourPlan.pages.contains(next) { page = next }
      case .back: page = .yourPlan
      default: break
      }
    }
  }
  func tap(_ id: String) async { await put(.tap(id)) }

  func line(_ kind: PlanLineKind) -> PlanLine? { planner.plan(at: now)?.line(kind) }
}
