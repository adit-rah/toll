import Foundation
import Messages
import PlanEngine
import Promises
import StandIns
import Synchronization

@testable import QuestionPages

final class TestLock: LockPart {
  private let kept = Mutex<UsualHours?>(nil)
  private let calendar: Calendar

  init(_ calendar: Calendar) { self.calendar = calendar }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.readOnly, status(at: now))
  }
  func status(at now: Date) -> LockStatus {
    let night = Night(containing: now, in: calendar)
    let span = usual()?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
    return LockStatus(.open, span: span, apps: 6, unlocksLeft: 3, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .setUsual(let hours) = command { kept.withLock { $0 = hours } }
    return .done(status(at: now))
  }
  func nights() -> [NightRecord] { [] }
  func usual() -> UsualHours? { kept.withLock { $0 } }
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

/// The person in the pictures, with the real plan and the real messages, answering.
final class Phone {
  let person = People.losesTrack
  let calendar = People.losesTrack.calendar
  let lock: TestLock
  let store = TestStore()
  let planner: Planner
  let messages: Messenger
  var own = OwnState()
  var now = Date.distantPast
  var page: PageID
  var state: Questions.State
  var sent: [AppCommand] = []

  init(_ page: PageID, health: String = "no") async {
    lock = TestLock(calendar)
    let held = calendar
    planner = Planner(store: store, lock: lock, calendar: { held })
    messages = Messenger(appName: "Dusk", plan: planner, calendar: { held })
    self.page = page
    state = Questions.State(leaving: LeavingKept())
    at(0, 13)
    planner.read(nights: (-28..<0).map(night), at: now)
    await tell(.health, health)
    await tell(.start, "yes")
    at(1, 13)
  }

  private func night(_ day: Int) -> SleepDay {
    at(day, 23, 40)
    return SleepDay(
      asleep: now, wake: now.addingTimeInterval(7 * 3600 + 20 * 60), zone: person.timeZone,
      from: .sleep)
  }

  /// Day 0 is a Sunday.
  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    let night = Night(year: 2027, month: 1, day: 3).adding(day, in: calendar)
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    (parts.hour, parts.minute) = (hour, minute)
    now = calendar.date(from: parts) ?? now
  }

  private func tell(_ question: PlanQuestion, _ answer: String) async {
    _ = await planner.send(.told(question: question.rawValue, answers: [answer]), at: now)
  }

  /// What a test says the plan is asking, as the app would put it.
  var asking: [PlanQuestion] = []

  private var facts: Facts {
    var facts = planner.facts(at: now)
    facts[.planAsks] = Fact(asking, source: .told, asOf: now)
    return facts
  }

  var snapshot: Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      plan: planner.plan(at: now),
      tonight: planner.tonight(Night(containing: now, in: calendar)),
      offer: planner.offer(at: now), situation: planner.situation(at: now),
      facts: facts, sky: .toronto, own: own)
  }

  var drawn: Page { Questions.page(page, state, snapshot) }

  func put(_ input: PageInput) async {
    for step in Questions.tap(input, on: page, &state, snapshot) {
      switch step {
      case .send(let command):
        sent.append(command)
        switch command {
        case .plan(let plan): _ = await planner.send(plan, at: now)
        case .answer(let id, let answer): await messages.answered(id, answer, at: now)
        case .own(let kept): _ = own.keepLeaving(kept)
        default: break
        }
      case .go(let next): if Questions.pages.contains(next) { page = next }
      case .back: page = .askLeaving
      default: break
      }
    }
  }

  var asked: String? { messages.question(for: snapshot)?.message.id }
}
