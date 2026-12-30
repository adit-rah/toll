import Foundation
import Pages
import PlanEngine
import Promises
import Synchronization

@testable import HealthPages
@testable import Messages
@testable import StandIns

/// The plan's own file, in memory.
private final class PlanFile: PlanStore {
  private let kept = Mutex<PlanStored>(.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// Someone whose nights bring an earlier lock after a week, unless something they say stops it.
final class Phone {
  let calendar: Calendar
  var nights: [NightRecord] = []
  let lock: StandInLock
  let planner: Planner
  var own = OwnState()
  var now: Date
  var page: PageID = .healthCheck
  var state = Health.State()
  var steps: [PageStep] = []

  init() async {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    self.calendar = calendar
    let held = calendar
    now = calendar.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 13))!
    let tonight = Night(containing: now, in: calendar)
    var slept: [SleepDay] = []
    for ago in 1...28 {
      if let span = tonight.adding(-ago, in: calendar).span(
        lock: .init(0, 40), unlock: .init(7), in: calendar)
      {
        slept.append(
          SleepDay(asleep: span.lock, wake: span.unlock, zone: "America/Toronto", from: .sleep))
      }
    }
    // A week with the lock, each night held to the end.
    for ago in 0..<7 {
      let night = tonight.adding(ago, in: calendar)
      if let span = night.span(lock: .init(0, 10), unlock: .init(7), in: calendar) {
        nights.append(.init(night: night, planned: span, start: .onTime, end: .onTime, version: 1))
      }
    }
    lock = StandInLock(People.typedTimes, nights: nights)
    planner = Planner(store: PlanFile(), lock: lock, calendar: { held })
    _ = await lock.send(
      .setUsual(UsualHours(every: .init(lock: .init(0, 10), unlock: .init(7)))), at: now)
    planner.read(nights: slept, at: now)
    _ = await planner.send(.told(question: "start", answers: ["yes"]), at: now)
    now = calendar.date(byAdding: .day, value: 7, to: now)!
  }

  var snapshot: Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      nights: nights, plan: planner.plan(at: now), situation: planner.situation(at: now),
      facts: planner.facts(at: now), sky: .toronto, own: own)
  }
  var drawn: Page { Health.page(page, state, snapshot) }

  func opens(_ page: PageID) {
    self.page = page
    state = Health.start(page, snapshot)
  }

  func put(_ input: PageInput) async {
    steps = Health.tap(input, on: page, &state, snapshot)
    for step in steps {
      switch step {
      case .go(let next): page = next
      case .send(.plan(let command)): _ = await planner.send(command, at: now)
      case .send(.own(let command)): _ = own.keepHealth(command)
      default: break
      }
    }
  }
  func tap(_ id: String) async { await put(.tap(id)) }

  /// The two offers that are cards and not the plan's: a nap, and a 10-day test. Everything else they
  /// wait for is true, so only what this person said can keep one back.
  func cards() -> Set<String> {
    let held = calendar
    var history = History()
    history.started = Night(containing: now, in: calendar).adding(-60, in: calendar)
    let messages = Messenger(
      appName: "App", plan: planner, history: history, calendar: { held })
    var ready = snapshot
    ready.now = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: now) ?? now
    ready.facts[.naps] = Fact(true, source: .told, asOf: now)
    ready.facts[.drinksCoffeeLate] = Fact(true, source: .told, asOf: now)
    ready.facts[.nightsKnown] = Fact(28, source: .told, asOf: now)
    let context = messages.context(ready)
    return Set(
      [Recipe.napBefore, .tryNoCoffee].filter { messages.approved($0, context) != nil }.map(\.id))
  }

  /// Whether an earlier lock comes in the next two weeks.
  func isOfferedEarlier() async -> Bool {
    let start = now
    defer { now = start }
    for day in 0..<14 {
      now = calendar.date(byAdding: .day, value: day, to: start)!
      if case .earlier = planner.offer(at: now)?.change { return true }
    }
    return false
  }
}
