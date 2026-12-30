import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// Setup gone through by someone who has a lock. Until "Start" the lock hears nothing at all.
@Suite struct AgainTests {
  enum Held: String, CaseIterable, Sendable { case open, paused, begins, earlier }
  /// What they answer on the way. Each reaches "Start" through other pages.
  enum Way: String, CaseIterable, Sendable {
    case keep, typed, weekends, bed, days, trouble, onlyTheLock, otherApps
  }

  /// Set up long ago, asleep at 11:30 and up at 7. Seen on a Thursday.
  static func phone(_ held: Held = .open) async -> Phone {
    let phone = await Phone()
    phone.sleeps(.init(23, 30), .init(7))
    phone.page = .sleepTimes
    for tap in ["health", "answered", "use-found"] { await phone.tap(tap) }
    await phone.chooseApps()
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(23) && phone.own[.setup]?.finished == true)
    if held == .paused { _ = await phone.lock.send(.pause(.chosen, until: nil), at: phone.now) }
    phone.go(7, held == .begins ? 22 : 19, held == .begins ? 59 : 0)
    phone.lock.opened(at: phone.now)
    if held == .earlier { await phone.agreeToAnEarlierNight() }
    phone.open()
    return phone
  }

  static func walk(_ phone: Phone, _ way: Way, at each: (Phone) async throws -> Void) async throws {
    for _ in 0..<20 {
      try await each(phone)
      if phone.page == .firstPlan { return }
      await goOn(phone, way)
    }
    Issue.record("never reached Start: \(phone.page) \(way)")
  }

  private static func goOn(_ phone: Phone, _ way: Way) async {
    switch phone.page {
    case .sleepTimes: await phone.tap([.typed, .weekends].contains(way) ? "type" : "health")
    case .typeTimes:
      await phone.put(.step("asleep", 6))
      if way == .weekends {
        await phone.choose("weekends", "differ")
      } else {
        await phone.tap("use")
      }
    case .keepsUp:
      switch way {
      case .bed: await phone.choose("keeps", "cantStopThinking")
      case .days: await phone.choose("keeps", "scheduleChanges")
      case .trouble: await phone.choose("keeps", "troubleSleeping")
      case .onlyTheLock: return await phone.tap("lock-only")
      default: break
      }
      await phone.tap("answered")
    case .howOften: await phone.choose("often", "often")
    case .lockTimes:
      await phone.put(.step("lock", -6))
      await phone.tap("use")
    case .lockDays:
      await phone.tap("evening-5")
      await phone.put(.step("lock", -6))
      phone.page = .lockDays
      await phone.tap("use")
    case .intoBed:
      await phone.put(.step("bed", -6))
      await phone.tap("bed-set")
    case .whichApps: await phone.tap(way == .otherApps ? "choose" : "keep-apps")
    default: if let main = phone.drawn.main { await phone.tap(main.id) }
    }
  }

  // MARK: - Before "Start"

  /// Everything there is to tap on every page, and every way out of it.
  @Test(arguments: Held.allCases, Way.allCases)
  func nothingReachesTheLockBeforeStart(_ held: Held, _ way: Way) async throws {
    let phone = await Self.phone(held)
    let before = Lock(phone)
    try await Self.walk(phone, way) { phone in
      let at: Comment = "\(phone.page) \(held) \(way)"
      #expect(Lock(phone) == before, at)
      for input in phone.drawn.inputs where !["start"].contains(input.id) {
        let other = Phone(copying: phone)
        await other.put(input.input)
        #expect(Lock(other) == before && other.asked.allSatisfy { $0 == .health }, "\(input) \(at)")
        #expect(!other.sent.contains { if case .lock = $0 { true } else { false } }, at)
      }
      #expect(phone.drawn.wayOut != nil, at)
      // The app is closed here, and opened again.
      let left = Phone(copying: phone)
      left.reopen()
      #expect(left.page == .tonight && Lock(left) == before, at)
      #expect(Setup.isHalfway(left.snapshot) == (phone.page != .setup), at)
      // The night after goes as it would have.
      let untouched = await Self.phone(held)
      let end = phone.now + 3 * 86_400
      #expect(left.lock.shut(until: end) == untouched.lock.shut(until: end), at)
    }
    #expect(phone.lock.refused.isEmpty)
  }

  @Test(arguments: Way.allCases)
  func whoeverComesBackGoesOnWhereTheyWere(_ way: Way) async throws {
    let phone = await Self.phone()
    try await Self.walk(phone, way) { _ in }
    let plan = phone.drawn
    phone.reopen()
    phone.open()
    await phone.tap("begin")
    #expect(phone.page == .firstPlan && phone.drawn == plan)
  }

  @Test func itStartsFromTheLocksOwnTimes() async throws {
    let phone = await Self.phone()
    // Moved by hand since: Tuesday is a time of its own.
    var own = try #require(phone.lock.usual())
    own.byWeekday[3] = .init(lock: .init(21, 30), unlock: .init(6))
    _ = await phone.lock.send(.setUsual(own), at: phone.now)
    let before = Lock(phone)
    try await Self.walk(phone, .keep) { _ in }
    let shown = Clock.nights(phone.drawn)
    #expect(own.byWeekday.allSatisfy { $1.isSame(as: shown[$0]) }, "\(shown)")
    await phone.tap("start")
    #expect(Lock(phone) == before)
    #expect(phone.page == .started && phone.drawn.title?.text == "Apps lock at 11:00\u{a0}pm.")
  }

  /// Said here, it counts at once: until then an earlier lock could be offered.
  @Test func troubleSleepingIsHeardAtOnce() async throws {
    let phone = await Self.phone()
    await phone.tap("begin")
    await phone.tap("health")
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
    phone.reopen()
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
  }

  /// The plan would take tonight's earlier lock back at once, so it hears this with "Start".
  @Test func anEarlierLockForTonightStaysUntilStart() async throws {
    let phone = await Self.phone(.earlier)
    let before = Lock(phone)
    try await Self.walk(phone, .trouble) { _ in }
    #expect(Lock(phone) == before && !phone.snapshot.situation.contains(.troubleSleeping))
    phone.reopen()
    phone.open()
    await phone.tap("begin")
    #expect(phone.state.hasTrouble && Lock(phone) == before)
    await phone.tap("start")
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
    // Tonight is a usual night again, at the time they chose on the way.
    let after = phone.lock.status(at: phone.now)
    #expect(after.tonight == nil)
    #expect(after.span?.lock == Phone.date(7, 22, 30, phone.calendar))
    #expect(phone.own[.setup]?.untold == nil && phone.own[.setup]?.halfway == nil)
  }

  /// Whoever never comes back has still said it. The plan hears it once that night is over.
  @Test func leftHalfwayThePlanHearsItAfterThatNight() async throws {
    let phone = await Self.phone(.earlier)
    try await Self.walk(phone, .trouble) { _ in }
    phone.reopen()
    #expect(Setup.owed(phone.snapshot).isEmpty)
    phone.lock.iPhone.live(to: Phone.date(8, 13, 0, phone.calendar))
    phone.go(8, 13)
    phone.lock.opened(at: phone.now)
    await phone.carryOut(Setup.owed(phone.snapshot))
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
    #expect(Setup.owed(phone.snapshot).isEmpty && Setup.isHalfway(phone.snapshot))
  }

  @Test func untickedAgainThePlanNeverHearsIt() async throws {
    let phone = await Self.phone(.earlier)
    let before = Lock(phone)
    try await Self.walk(phone, .trouble) { _ in }
    phone.page = .keepsUp
    await phone.choose("keeps", "troubleSleeping")
    try await Self.walk(phone, .keep) { _ in }
    await phone.tap("start")
    #expect(!phone.snapshot.situation.contains(.troubleSleeping))
    #expect(phone.lock.status(at: phone.now).span == before.status.span)
  }

  @Test func whileTheLockIsOnItOnlyLeadsHome() async {
    let phone = await Self.phone()
    phone.go(8, 1)
    phone.lock.opened(at: phone.now)
    phone.open()
    let before = Lock(phone)
    #expect(phone.drawn.main?.id == "home" && phone.drawn.others.isEmpty)
    await phone.tap("home")
    #expect(phone.page == .tonight && Lock(phone) == before && !Setup.isHalfway(phone.snapshot))
  }

  // MARK: - "Start"

  @Test(arguments: [Held.open, .paused], Way.allCases)
  func startDoesWhatThePageSaid(_ held: Held, _ way: Way) async throws {
    let phone = await Self.phone(held)
    let before = phone.lock.sent.count
    try await Self.walk(phone, way) { _ in }
    let promised = Clock.nights(phone.drawn)
    let picked = phone.lock.usual()
    await phone.tap("start")
    let sent = phone.lock.sent.dropFirst(before)
    #expect(phone.page == .started && !Setup.isHalfway(phone.snapshot))
    let changes = sent.filter { if case .setUsual = $0 { true } else { false } }
    // The plan takes the week and the weekend apart.
    #expect(changes.count <= (way == .weekends ? 2 : 1), "\(sent)")
    if way == .keep { #expect(changes.isEmpty && phone.lock.usual() == picked) }
    #expect(sent.contains(.resume) == (held == .paused))
    #expect(phone.asked.filter { $0 != .health } == (way == .otherApps ? [.chooseApps] : []))
    #expect(promised.count == 7)
    for (evening, hours) in promised {
      #expect(
        phone.lock.usual()?.byWeekday[evening]?.isSame(as: hours) == true, "\(way) \(evening)")
    }
    let next = try #require(phone.snapshot.lock.span?.lock)
    #expect(phone.drawn.says.contains("Apps lock at \(phone.time(next))."), "\(phone.drawn.says)")
    #expect(phone.lock.refused.isEmpty)
    await phone.tap("window")
    #expect(phone.page == .firstWindow)
  }

  /// The page was drawn a minute before the lock, and tapped a minute after.
  @Test func newTimesWaitForMorning() async throws {
    let phone = await Self.phone(.begins)
    try await Self.walk(phone, .typed) { _ in }
    let promised = Clock.nights(phone.drawn)
    phone.go(7, 23, 1)
    phone.lock.opened(at: phone.now)
    await phone.tap("start")
    #expect(phone.snapshot.lock.isLocked && phone.hours?.lock == TimeOfDay(23))
    #expect(phone.page == .started)
    #expect(phone.drawn.says.contains("Your new times start when apps unlock."))
    phone.go(8, 9)
    phone.lock.opened(at: phone.now)
    #expect(phone.hours?.isSame(as: promised[4]) == true && !phone.snapshot.lock.isNight)
  }

  @Test func aLockThatRefusesIsSaidToHaveRefused() async throws {
    let phone = await Self.phone()
    let before = phone.lock.usual()
    try await Self.walk(phone, .typed) { _ in }
    phone.lock.refuse(.timerRefused)
    await phone.tap("start")
    #expect(phone.lock.usual() == before && phone.page == .started)
    var now = phone.snapshot
    now.facts[FactKey<LockAnswer.Refusal>("lock.refused")] = Fact(
      .timerRefused, source: .told, asOf: phone.now)
    let says = Setup.page(.started, phone.state, now).says
    #expect(says.contains("Your lock didn’t change."))
    #expect(says.contains("iPhone didn’t take the lock times."))
    await phone.tap("fix")
    #expect(phone.page == .typeTimes && Setup.isHalfway(phone.snapshot))
  }
}

/// What the lock is and has heard, to see that nothing moved.
private struct Lock: Equatable {
  let sent: [LockCommand]
  let usual: UsualHours?
  let status: LockStatus

  init(_ phone: Phone) {
    (sent, usual) = (phone.lock.sent, phone.lock.usual())
    status = phone.lock.status(at: phone.now)
  }
}

extension Phone {
  /// Something starts early tomorrow, and they said yes to a lock that comes earlier tonight.
  fileprivate func agreeToAnEarlierNight() async {
    _ = await planner.send(.told(question: PlanQuestion.health.rawValue, answers: ["no"]), at: now)
    planner.calendarTimes(lastEnd: nil, firstStart: Self.date(8, 7, 0, calendar), at: now)
    if let offer = planner.offer(at: now) {
      _ = await planner.send(.answer(offer.id, yes: true), at: now)
    }
    let tonight = lock.status(at: now)
    #expect(tonight.tonight == .planned)
    #expect(tonight.span.map { $0.lock < Self.date(7, 23, 0, calendar) } == true)
  }

  /// "Finish setting up" and "Go through setup again" both open this.
  fileprivate func open() {
    page = .setup
    state = Setup.start(page, snapshot)
    asked = []
    sent = []
  }
}

extension Page {
  /// Everything on it that can be tapped or moved.
  fileprivate var inputs: [(id: String, input: PageInput)] {
    var all = ([main].compactMap { $0 } + others).map { ($0.id, PageInput.tap($0.id)) }
    for part in parts {
      switch part {
      case .steppers(let some):
        all += some.flatMap { [($0.id, .step($0.id, 1)), ($0.id, .step($0.id, -1))] }
      case .choices(let id, let some, _, _): all += some.map { ($0.id, .choose(id, $0.id)) }
      case .rows(let rows): all += rows.map { ($0.id, .tap($0.id)) }
      case .button(let button): all.append((button.id, .tap(button.id)))
      case .card(let card): if let id = card.opens { all.append((id, .tap(id))) }
      default: break
      }
    }
    return all
  }
}
