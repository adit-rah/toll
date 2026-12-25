import Foundation
import Promises
import StandIns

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
  private let hasNoneLeft: Bool
  private let cannotRead: Bool
  private let standing: Scenario.FriendsState?
  private let slept: Int?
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
    hasNoneLeft = scenario.state == .noneLeft
    cannotRead = scenario.state == .unreadable
    standing = scenario.friends
    slept = scenario.slept
    lock = StandInLock(
      person, nights: scenario.state == .late ? Self.lateNight(person, scenario) : [])
    plan = StandInPlan(person)
    friends = StandInFriendsPart(isNew ? [] : StandInFriends.some(person.friends))
    begins =
      Snapshot.standIn(person, at: scenario.time).now
    self.clock = clock
    opened = clock()
    lock.pretend(scenario.state.map { $0.lock(at: begins) })
  }

  /// Last night, locked 14 minutes after its time.
  private static func lateNight(_ person: Person, _ scenario: Scenario) -> [NightRecord] {
    let night = Night(
      containing: Snapshot.standIn(person, at: scenario.time).now, in: person.calendar)
    let lock = person.asleep.adding(-30).rounded(to: 10)
    guard let span = night.span(lock: lock, unlock: person.awake, in: person.calendar) else {
      return []
    }
    return [
      NightRecord(
        night: night, planned: span, start: .late(minutes: 14), end: .onTime, version: 0)
    ]
  }

  /// Last night as the phone would report it, awake a few minutes before the usual time.
  private func report(_ minutes: Int, in snapshot: inout Snapshot) {
    let before = snapshot.night.adding(-1, in: person.calendar)
    guard let usual = before.date(at: person.awake, in: person.calendar) else { return }
    let awake = usual.addingTimeInterval(-300)
    let asleep = awake.addingTimeInterval(Double(-60 * minutes))
    let source = Source.measured(nights: 28)
    snapshot.facts[.lastNightMinutes] = Fact(minutes, source: source, asOf: awake)
    snapshot.facts[.lastNight] = Fact(
      Span(lock: asleep, unlock: awake), source: source, asOf: awake)
  }

  private var now: Date { begins.addingTimeInterval(clock().timeIntervalSince(opened)) }

  public func snapshot() -> Snapshot {
    let now = now
    let calendar = person.calendar
    let night = Snapshot.tonightsNight(at: now, usual: lock.usual(), calendar: calendar)
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      rules: lock.rules(), daytime: lock.daytime(), nights: lock.nights(), plan: plan.plan(at: now),
      tonight: plan.tonight(night), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation,
      facts: .standIn(person, at: now), tasks: tasks, window: window, sky: sky,
      friends: friends.friends(at: now), myLook: friends.myLook(), allowed: allowed,
      friendsNow: friends.now(at: now))
    if hasNoneLeft { snapshot.lock = snapshot.lock.withNoneLeft }
    if let slept { report(slept, in: &snapshot) }
    if cannotRead { snapshot.planState = .unreadable }
    if isNew {
      snapshot.usual = nil
      snapshot.plan = nil
      snapshot.tonight = nil
      snapshot.facts = Facts()
      snapshot.myLook = nil
      snapshot.friendsNow = FriendsNow()
    }
    stand(&snapshot.friendsNow)
    if !isNew {
      // For renders only: two months of nights, and two weeks of free time.
      let sunday = night.adding(1 - night.weekday(in: calendar) % 7, in: calendar)
      let review = night.weekday(in: calendar) == 7 ? night : sunday
      snapshot.past = (-62..<0).map { back in
        let day = night.adding(back, in: calendar)
        let span = day.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7), in: calendar)
        return PastNight(
          day, NightRecord(night: day, planned: span, start: .onTime, end: .onTime, version: 1))
      }
      let free = [95, 40, 30, 90, 105, 45, 35, 30, 25, 40, 45, 60, 35, 50]
      snapshot.facts[.lastReview] = Fact(review.adding(-7, in: calendar), source: .told, asOf: now)
      if person.id == "steps-only" {
        snapshot.facts[.sleepTracked] = Fact(false, source: .told, asOf: now)
      }
      snapshot.freeNights = (-14..<0).map {
        FreeNight(review.adding($0, in: calendar), minutes: free[$0 + 14])
      }
    }
    return snapshot
  }

  private func stand(_ friends: inout FriendsNow) {
    switch standing {
    case .offline: friends.isOffline = true
    case .elsewhere: friends.place = .elsewhere
    case .looking:
      friends.place = .looking
      friends.friends = []
    case .joining:
      guard let link = URL(string: "https://example.com/sea/arch/wood#made-up") else { return }
      friends.joining = .window(
        link,
        FriendWindow(
          look: .init(window: .openSea, shape: .arch, frame: .wood), hour: .evening, lightIsOn: true
        )
      )
    case .hung:
      friends.justHung = friends.friends.first.map { [$0.id] } ?? []
      friends.mayChooseWindow = true
    case nil: break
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

extension LockStatus {
  /// The same, with this week's 5-minute unlocks used up.
  fileprivate var withNoneLeft: LockStatus {
    LockStatus(
      state, span: span, apps: apps, unlocksLeft: 0, version: version, tonight: tonight,
      daytime: daytime, waiting: waiting, hasNoTimerToLock: hasNoTimerToLock)
  }
}
