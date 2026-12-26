import Alarm
import Foundation
import Promises
import StandIns
import TellUsPages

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
  private let test: Scenario.TestState?
  private let day: Scenario.DayState?
  private let snag: Snag.What?
  private var window = WindowID.rooftops
  private var sky = SkyPlace.toronto
  private var tasks: [TomorrowsTask] = []
  private var allowed: [SystemQuestion: Bool] = [:]
  private var alarms = StandInAlarms()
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
    test = scenario.test
    day = scenario.day
    snag = scenario.snag
    lock = StandInLock(
      person, nights: scenario.state == .late ? Self.lateNight(person, scenario) : [])
    plan = StandInPlan(person)
    friends = StandInFriendsPart(isNew ? [] : StandInFriends.some(person.friends))
    begins =
      Snapshot.standIn(
        person, at: scenario.time,
        night: Night(year: 2026, month: 12, day: scenario.isFriday ? 25 : 23)
      ).now
    if scenario.hasAlarm {
      allowed[.alarms] = true
      alarms.keep(.plan(.setLine(.alarm, .init(7), ends: nil)), at: begins)
    }
    if scenario.hasNoAlarms { allowed[.alarms] = false }
    if scenario.hasTasks {
      let night = Night(year: 2026, month: 12, day: scenario.isFriday ? 25 : 23)
      tasks = [
        "Email Priya about the deck", "Pay the phone bill", "Book the dentist",
        "Worried about work",
      ].enumerated().compactMap { place, text in
        UUID(uuidString: "00000000-0000-4000-8000-00000000000\(place)")
          .map { TomorrowsTask(id: $0, text: text, night: night) }
      }
    }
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

  /// Render-only: what these pages need. Never merged.
  private func fixtures(_ snapshot: inout Snapshot) {
    let calendar = person.calendar
    let then = snapshot.now.addingTimeInterval(-864_000)
    let big = Night(year: 2027, month: 1, day: 6)
    func fact<V>(_ value: V) -> Fact<V> { Fact(value, source: .told, asOf: then) }
    if person.id == "far-friend" {
      for situation in [Situation.newBaby, .hardTime, .shifts, .ramadan, .somethingBig] {
        snapshot.situation.insert(situation)
        snapshot.planHistory.append(
          PlanEvent(
            at: then, what: .situation(situation, true), after: TimeOfDay(23, 10), why: .saidKeep))
      }
      snapshot.situation.remove(.healthCaution)
      let gone = snapshot.night.adding(-120, in: calendar)
      snapshot.past = [
        PastNight(
          gone, NightRecord(night: gone, planned: nil, start: .onTime, end: .onTime, version: 0))
      ]
      snapshot.facts[.zoneChanged] = fact(snapshot.night)
      snapshot.facts[.comingUp] = fact(ComingUp(first: big, last: big))
      snapshot.facts[.comingUpTimes] = fact(
        ComingUpTimes(
          tasks: TimeOfDay(22, 20), weekendTasks: TimeOfDay(22, 50), secondAlarm: TimeOfDay(6, 35),
          weekendSecondAlarm: TimeOfDay(8, 5)))
    }
    if person.id == "steps-only" {
      snapshot.own[.declinedHere] = true
      snapshot.facts[.fullWeek] = fact(Night(year: 2026, month: 12, day: 28))
      snapshot.facts[.fullWeekDays] = fact(4)
      if let monday = Night(year: 2026, month: 12, day: 21).date(
        at: TimeOfDay(7, 30), in: calendar)
      {
        snapshot.now = monday
      }
    }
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
    // The free time of this noon-to-noon night, so the morning after still has last evening's.
    let lines = plan.tonight(Night(containing: now, in: calendar))?.lines ?? []
    if let free = lines.first(where: { $0.line.kind == .freeTime }), let end = free.ends,
      free.at < end
    {
      snapshot.freeTime = DateInterval(start: free.at, end: end)
      snapshot.lastFreeTime = end <= now ? snapshot.freeTime : nil
    }
    if hasNoneLeft { snapshot.lock = snapshot.lock.withNoneLeft }
    alarms.show(in: &snapshot)
    snapshot.own[.thisApp] = ThisApp(app: "1.0.0 (1)", iOS: "26.5", address: "us@example.com")
    if let slept { report(slept, in: &snapshot) }
    if cannotRead { snapshot.planState = .unreadable }
    fixtures(&snapshot)
    if let snag {
      snapshot.snag = .standIn(snag, at: now)
      snapshot.snagToTell = snag
    }
    if isNew {
      snapshot.usual = nil
      snapshot.plan = nil
      snapshot.tonight = nil
      snapshot.facts = Facts()
      snapshot.myLook = nil
      snapshot.friendsNow = FriendsNow()
    }
    standing?.stand(&snapshot.friendsNow, at: now)
    test?.stand(&snapshot)
    day?.stand(&snapshot)
    return snapshot
  }

  /// iPhone says yes to everything. Nothing is called, texted, opened or shared.
  public func carryOut(_ step: PageStep) async -> PageInput? {
    asked.append(step)
    switch step {
    case .ask(let question):
      let answer = allowed[question] ?? true
      allowed[question] = answer
      return .answered(question, answer)
    case .send(let command):
      await send(command)
      return nil
    case .stopListening:
      return .heard("Post the form. Call the bank.")
    case .go, .back, .close, .call, .text, .openLink, .share, .fade, .listen:
      return nil
    }
  }

  private func send(_ command: AppCommand) async {
    let now = now
    alarms.keep(command, at: now)
    switch command {
    case .lock(let command): _ = await lock.send(command, at: now)
    case .plan(let command): _ = await plan.send(command, at: now)
    case .friends(let command): _ = await friends.send(command, at: now)
    case .window(let command): change(command, at: now)
    case .evening(let command): change(command, at: now)
    case .open(let page): toOpen = (page, (toOpen?.count ?? 0) + 1)
    // Nothing here says anything, and what a feature keeps for itself has no part to go to.
    case .answer, .own, .turn: break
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

extension Snag {
  /// What a phone with this trouble would report.
  fileprivate static func standIn(_ what: What, at now: Date) -> Snag {
    let hasStopped = what == .crashed
    return Snag(
      app: "1.0", iOS: "26.5", phone: "iPhone18,1",
      events: [
        Event(
          what, times: 2, last: now, file: hasStopped ? nil : "plan.json",
          error: what == .notSaved ? "NSCocoaErrorDomain 640" : nil)
      ],
      files: [File(name: "plan.json", bytes: 5_000), File(name: "messages.json", bytes: 12_000)],
      frames: hasStopped ? ["Toll + 81240", "SwiftUI + 90112"] : [])
  }
}

extension OwnKey where Value == Bool {
  fileprivate static var declinedHere: Self { .init("calendarDeclined") }
}
