import Foundation
import Promises
import StandIns
import SundayPages

/// The app with every part standing in. What's done to it stays done until it's let go.
@MainActor public final class StandInApp {
  private let person: Person
  private let lock: StandInLock
  private let plan: StandInPlan
  private let friends: StandInFriendsPart
  /// The moment it began at, moved on by however long it's been open.
  private let begins: Date
  private let opened: Date
  private let clock: @Sendable () -> Date
  private let isNew: Bool
  private var window = WindowID.rooftops
  private var sky = SkyPlace.toronto
  private var tasks: [TomorrowsTask] = []
  private var allowed: [SystemQuestion: Bool] = [:]
  /// Every step it was asked for, in order, so a test can look.
  public private(set) var asked: [PageStep] = []
  /// The page a command asked to open, and how many have been asked for.
  public private(set) var toOpen: (page: PageID, count: Int)?

  /// `clock` is only read for how long it's been, so a stopped one gives the same picture twice.
  public init(_ scenario: Scenario, clock: @escaping @Sendable () -> Date) {
    person = scenario.made
    isNew = scenario.state == .new
    lock = StandInLock(person)
    plan = StandInPlan(person)
    friends = StandInFriendsPart(isNew ? [] : StandInFriends.some(person.friends))
    begins =
      Snapshot.standIn(person, at: scenario.time).now
    self.clock = clock
    opened = clock()
    lock.pretend(scenario.state.map { $0.lock(at: begins) })
  }

  private var now: Date { begins.addingTimeInterval(clock().timeIntervalSince(opened)) }

  public func snapshot() -> Snapshot {
    let now = now
    let calendar = person.calendar
    let night = Night(containing: now, in: calendar)
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      rules: lock.rules(), daytime: lock.daytime(), nights: lock.nights(), plan: plan.plan(at: now),
      tonight: plan.tonight(night), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation,
      facts: .standIn(person, at: now), tasks: tasks, window: window, sky: sky,
      friends: friends.friends(at: now), myLook: friends.myLook(), allowed: allowed)
    if isNew {
      snapshot.usual = nil
      snapshot.plan = nil
      snapshot.tonight = nil
      snapshot.facts = Facts()
      snapshot.myLook = nil
    }
    fixtures(&snapshot)
    return snapshot
  }

  private func fixtures(_ snapshot: inout Snapshot) {
    let now = snapshot.now
    let calendar = snapshot.calendar
    let night = snapshot.night
    let sunday = night.adding(1 - night.weekday(in: calendar) % 7, in: calendar)
    let review = night.weekday(in: calendar) == 7 ? night : sunday
    func said<V>(_ value: V) -> Fact<V> { Fact(value, source: .told, asOf: now) }
    snapshot.past = (-62..<0).map { back in
      let day = night.adding(back, in: calendar)
      let start: NightRecord.Start = back == -3 ? .never : .onTime
      return PastNight(day, NightRecord(night: day, planned: day.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7), in: calendar), start: start, end: .onTime, version: 1))
    }
    let times = [(6, 55), (7, 5), (6, 50), (7, 0), (7, 2), (8, 10), (8, 25)]
    snapshot.facts[.awake] = said(TimeOfDay(7))
    snapshot.facts[.recentWakeUps] = said((-7..<0).map {
      WakeUp(review.adding($0, in: calendar), TimeOfDay(times[$0 + 7].0, times[$0 + 7].1))
    })
    let asleep = [(23, 40), (23, 30), (23, 45), (0, 40), (0, 20), (23, 40), (23, 30)]
    snapshot.facts[.recentSleepStarts] = said((-7..<0).map {
      SleepStart(night.adding($0, in: calendar), TimeOfDay(asleep[$0 + 7].0, asleep[$0 + 7].1))
    })
    snapshot.facts[.sleepTracked] = said(true)
    snapshot.facts[.lastReview] = said(review.adding(-7, in: calendar))
    snapshot.facts[.asksAfternoons] = said(true)
    snapshot.facts[.twelveWeeks] = said(TwelveWeeks(.longer, before: 400, after: 425))
    snapshot.facts[.planAsks] = said([.awakeLonger, .sooner])
    snapshot.facts[.lockMoved] = said(LockMoved(minutes: 30, weeks: 2))
    snapshot.facts[.wantsMoreSleep] = said(true)
    var own = OwnState()
    _ = (try? OwnCommand("sunday", SundayKept())).map { own.keepSunday($0) }
    snapshot.own = own
    snapshot.myLook = .init(window: .rooftops, shape: .panes, frame: .white)
    snapshot.offer = PlanOffer(
      id: UUID(uuid: (1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1)),
      change: .earlier(lock: TimeOfDay(22, 55)), ends: now + 86_400)
    snapshot.planHistory = [3, 14, 40].map {
      PlanEvent(at: now - Double($0) * 86_400, what: .added(.lastCoffee))
    }
    switch person.id {
    case "typed-times": snapshot.own = OwnState()
    case "cant-stop-thinking":
      snapshot.facts[.twelveWeeks] = said(TwelveWeeks(.same, before: 400, after: 405))
      snapshot.facts[.illNights] = said((-30..<(-23)).map { night.adding($0, in: calendar) })
    case "sleeps-fine":
      snapshot.offer = nil
      snapshot.holdingStill = .newChangeSettling
    case "insomnia":
      snapshot.facts[.earlierStopped] = said(true)
      snapshot.situation = []
    case "steps-only":
      snapshot.facts[.sleepTracked] = said(false)
      snapshot.facts[.recentSleepStarts] = nil
    case "new-parent":
      snapshot.own = OwnState()
      snapshot.past = []
      snapshot.facts = Facts()
      snapshot.situation = []
    default: break
    }
  }

  /// iPhone says yes to everything. Nothing is called, texted, opened or shared.
  public func carryOut(_ step: PageStep) async -> PageInput? {
    asked.append(step)
    switch step {
    case .ask(let question):
      allowed[question] = true
      return .answered(question, true)
    case .send(let command):
      await send(command)
      return nil
    case .go, .back, .close, .call, .text, .openLink, .share, .fade:
      return nil
    }
  }

  private func send(_ command: AppCommand) async {
    let now = now
    switch command {
    case .lock(let command): _ = await lock.send(command, at: now)
    case .plan(let command): _ = await plan.send(command, at: now)
    case .friends(let command): _ = await friends.send(command, at: now)
    case .window(let command): change(command, at: now)
    case .evening(let command): change(command, at: now)
    case .open(let page): toOpen = (page, (toOpen?.count ?? 0) + 1)
    // Nothing here says anything, and what a feature keeps for itself has no part to go to.
    case .answer, .own: break
    }
  }

  private func change(_ command: WindowCommand, at now: Date) {
    switch command {
    case .use(let id), .tryTonight(let id), .choseFree(let id):
      if !lock.status(at: now).isLocked { window = id }
    case .setSky(let place): sky = place
    case .buy, .restore, .movingDetails: break
    }
  }

  private func change(_ command: EveningCommand, at now: Date) {
    let night = Night(containing: now, in: person.calendar)
    switch command {
    case .saveTask(let id, let text):
      if let index = tasks.firstIndex(where: { $0.id == id }) {
        tasks[index].text = text
      } else {
        tasks.append(TomorrowsTask(id: id, text: text, night: night))
      }
    case .tick(let id, let done):
      for index in tasks.indices where tasks[index].id == id { tasks[index].done = done }
    case .deleteTask(let id): tasks.removeAll { $0.id == id }
    default: break
    }
  }
}
