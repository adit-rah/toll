import Alarm
import Foundation
import Pages
import Promises
import SettingsPages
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
  private let unlocksLeft: Int?
  private let isMeasuredFor22: Bool
  private let isDaytime: Bool
  private let cannotRead: Bool
  private let standing: Scenario.FriendsState?
  private let slept: Int?
  private let test: Scenario.TestState?
  private let shop: Scenario.ShopState?
  private let day: Scenario.DayState?
  private let looksAhead: Bool
  private let offer: Scenario.OfferState?
  private let past: Scenario.PastState?
  private let snag: Snag.What?
  private let lockedLongAgo: Bool
  private let home: Scenario.HomeState?
  private var window = WindowID.rooftops
  private var sky: SkyPlace
  private var tasks: [TomorrowsTask] = []
  private var asksAboutFreeTime = true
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
    unlocksLeft = scenario.state == .noneLeft ? 0 : scenario.hasUsedOne ? 2 : nil
    isMeasuredFor22 = scenario.isMeasuredFor22
    isDaytime = scenario.state == .daytime
    cannotRead = scenario.state == .unreadable
    standing = scenario.friends
    slept = scenario.slept
    test = scenario.test
    day = scenario.day
    shop = scenario.shop
    looksAhead = scenario.looksAhead
    offer = scenario.offer
    home = scenario.home
    past = scenario.past
    snag = scenario.snag
    lockedLongAgo = scenario.lastLockedLongAgo
    lock = StandInLock(
      person, nights: scenario.state == .late ? Self.lateNight(person, scenario) : [])
    plan = StandInPlan(person)
    // Sunday's, so that the morning after it is a Monday.
    let date = home == .fullWeek ? 27 : scenario.isFriday ? 25 : 23
    let night = scenario.night ?? Night(year: 2026, month: 12, day: date)
    begins = Snapshot.standIn(person, at: scenario.time, night: night).now
    let some =
      scenario.friends == .named
      ? StandInFriends.named(on: night) : StandInFriends.some(person.friends)
    friends = StandInFriendsPart(isNew ? [] : some)
    if let chosen = scenario.window { window = chosen }
    sky = scenario.isSnowy ? .toronto : .torontoWithoutSnow
    if scenario.allowsScreenTime { allowed[.screenTime] = true }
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
    if scenario.state != .skipped || !lock.skip(at: begins) {
      let unlocks = lock.status(at: begins).span?.unlock
      lock.pretend(scenario.state.map { $0.lock(at: begins, unlocks: unlocks) })
    }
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
    let daytime = StandInDaytime.of(person)
    let places = lock.places().map {
      PlaceNow(id: $0.id, name: $0.name, allowed: daytime?.allowed ?? true)
    }
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      rules: lock.rules(), daytime: lock.daytime(), nights: lock.nights(), plan: plan.plan(at: now),
      tonight: plan.tonight(night), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation,
      facts: .standIn(person, at: now), tasks: tasks, window: window, sky: sky,
      friends: friends.friends(at: now), myLook: friends.myLook(), allowed: allowed,
      friendsNow: friends.now(at: now), places: places,
      would: { [lock] in lock.would($0, at: now) })
    // The free time of this noon-to-noon night, so the morning after still has last evening's.
    let lines = plan.tonight(Night(containing: now, in: calendar))?.lines ?? []
    snapshot.asksAboutFreeTime = asksAboutFreeTime
    if let free = lines.first(where: { $0.line.kind == .freeTime }), let end = free.ends,
      free.at < end
    {
      snapshot.freeTime = DateInterval(start: free.at, end: end)
      snapshot.lastFreeTime = end <= now && asksAboutFreeTime ? snapshot.freeTime : nil
    }
    if let unlocksLeft { snapshot.lock = snapshot.lock.with(unlocksLeft: unlocksLeft) }
    if isMeasuredFor22 {
      snapshot.facts[.asleep] = Fact(
        person.asleep, within: person.spread, source: .measured(nights: 22), asOf: now)
    }
    if isDaytime {
      snapshot.lock = snapshot.lock.heldByDay(snapshot.daytime, at: now, in: calendar)
    }
    alarms.show(in: &snapshot)
    snapshot.own[.thisApp] = ThisApp(app: "1.0.0 (1)", iOS: "26.5", address: "us@example.com")
    snapshot.own[.version] = "2.0"
    if let slept { report(slept, in: &snapshot) }
    if lockedLongAgo {
      let last = night.adding(-75, in: calendar)
      snapshot.past = [
        PastNight(
          last, NightRecord(night: last, planned: nil, start: .onTime, end: .onTime, version: 1))
      ]
    }
    if cannotRead { snapshot.planState = .unreadable }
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
    // As in the real app, which looks for no early starts yet.
    snapshot.own.hideInSettings([.earlyStarts])
    if looksAhead {
      let first = night.adding(10, in: calendar)
      snapshot.facts[.comingUp] = Fact(
        ComingUp(first: first, last: first.adding(2, in: calendar)), source: .told, asOf: now)
      snapshot.facts[.freeTimeWas] = Fact([true, false, true], source: .told, asOf: now)
    }
    test?.stand(&snapshot)
    day?.stand(&snapshot)
    offer?.stand(&snapshot)
    home?.stand(&snapshot)
    past?.stand(&snapshot)
    shop?.stand(&snapshot)
    return snapshot
  }

  /// iPhone says yes to everything. Nothing is called, texted, opened or shared.
  public func carryOut(_ step: PageStep) async -> PageInput? {
    asked.append(step)
    switch step {
    case .chooseApps(let id):
      await send(.lock(.choose(AppChoice(count: 3), for: id)))
      return .choseApps(id, 3)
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
    case .stopAskingAboutFreeTime: asksAboutFreeTime = false
    case .askAboutFreeTime(let asks): asksAboutFreeTime = asks
    default: break
    }
  }
}

extension LockStatus {
  /// The same, with this many of this week's 5-minute unlocks left.
  fileprivate func with(unlocksLeft: Int) -> LockStatus {
    LockStatus(
      state, span: span, apps: apps, unlocksLeft: unlocksLeft, version: version, tonight: tonight,
      daytime: daytime, waiting: waiting, hasNoTimerToLock: hasNoTimerToLock)
  }
}

extension LockStatus {
  /// The person's daytime lock holding until its hours end, or one made up for someone with none.
  fileprivate func heldByDay(
    _ locks: [DaytimeLock], at now: Date, in calendar: Calendar
  ) -> LockStatus {
    let ends = locks.first?.to ?? TimeOfDay(17, 0)
    let parts = DateComponents(hour: ends.hour, minute: ends.minute)
    let until =
      calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime)
      ?? now.addingTimeInterval(3600)
    let on = DaytimeOn(
      id: locks.first?.id ?? UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9)),
      name: locks.first?.name ?? "Study", until: until)
    return LockStatus(
      state, span: Span(lock: now.addingTimeInterval(-600), unlock: until), apps: apps,
      unlocksLeft: unlocksLeft, version: version, daytime: [on], daytimeApps: daytimeApps)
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
