import Foundation
import PlanEngine
import Promises
import ScreenCheck
import StandIns
import Synchronization
import Testing
import Words

@testable import HealthPages

/// The plan's own file, in memory.
private final class PlanFile: PlanStore {
  private let kept = Mutex<PlanStored>(.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// Someone whose nights bring an earlier lock after a week, unless something they say stops it.
private final class Phone {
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

/// Who may be offered an earlier lock, asked of the real plan.
@Suite struct HealthSafetyTests {
  @Test func nothingBeforeTheQuestionAndAnOfferAfterNone() async {
    let phone = await Phone()
    #expect(await !phone.isOfferedEarlier())
    await phone.tap("none")
    #expect(phone.steps.last == .close)
    #expect(await phone.isOfferedEarlier())
  }

  @Test(arguments: Health.Condition.allCases)
  func anyOfThemStopsItAndIsNotNamed(_ one: Health.Condition) async throws {
    let phone = await Phone()
    await phone.put(.choose("conditions", one.rawValue))
    #expect(phone.drawn.main?.label.text == "Continue")
    await phone.tap("some")
    #expect(phone.page == .testsOff && phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
    #expect(!"\(phone.steps)".contains(one.rawValue))
    let kept = try JSONEncoder().encode(try #require(phone.own[.health]))
    #expect(!String(decoding: kept, as: UTF8.self).contains(one.rawValue))
  }

  @Test func skippingStopsItToo() async {
    let phone = await Phone()
    await phone.tap("skip")
    #expect(phone.steps.last == .close && phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
  }

  /// Closed with the ×, or left with rows ticked: nobody has answered, so nothing is offered.
  @Test func closingItAnswersNothing() async {
    let phone = await Phone()
    await phone.put(.choose("conditions", "epilepsy"))
    #expect(phone.steps.isEmpty)
    phone.opens(.healthCheck)
    #expect(phone.drawn.main?.label.text == "None of these")
    #expect(await !phone.isOfferedEarlier())
  }

  @Test func anAnswerCanChangeBothWays() async {
    let phone = await Phone()
    await phone.tap("none")
    #expect(await phone.isOfferedEarlier())
    phone.opens(.healthCheck)
    await phone.put(.choose("conditions", "medicine"))
    await phone.tap("some")
    #expect(await !phone.isOfferedEarlier())
    await phone.tap("change")
    #expect(phone.page == .healthCheck)
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(!phone.snapshot.situation.contains(.healthCaution))
    #expect(await phone.isOfferedEarlier())
  }

  @Test(arguments: HealthSign.allCases)
  func anySignStopsItAndTheCheckCantTakeItBack(_ sign: HealthSign) async {
    let phone = await Phone()
    await phone.tap("none")
    phone.opens(.healthSigns)
    #expect(phone.drawn.main?.enabled == false)
    await phone.put(.choose("signs", sign.rawValue))
    await phone.tap("signs-set")
    #expect(phone.page == .seeADoctor && phone.snapshot.situation.contains(.healthCaution))
    for answer in ["none", "skip"] {
      phone.opens(.healthCheck)
      await phone.tap(answer)
      #expect(phone.snapshot.situation.contains(.healthCaution))
    }
    phone.opens(.healthCheck)
    await phone.put(.choose("conditions", "pregnant"))
    await phone.tap("some")
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
  }

  /// The other way round: a sign on top of a condition stays after the condition is taken back.
  @Test func aSignAfterAConditionStays() async {
    let phone = await Phone()
    await phone.put(.choose("conditions", "pregnant"))
    await phone.tap("some")
    phone.opens(.healthSigns)
    await phone.put(.choose("signs", "snores"))
    await phone.tap("signs-set")
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(await !phone.isOfferedEarlier())
  }

  /// "None of these" about their nights says nothing about the check nobody has shown them.
  @Test func noSignsIsNotAClearCheck() async {
    let phone = await Phone()
    phone.opens(.healthSigns)
    await phone.tap("no-signs")
    #expect(phone.steps.last == .close && phone.own[.health]?.askedSigns == true)
    #expect(await !phone.isOfferedEarlier())
  }

  @Test func theDrivingWarningIsForWhoeverFallsAsleepByDay() async {
    for sign in HealthSign.allCases {
      let phone = await Phone()
      phone.opens(.healthSigns)
      await phone.put(.choose("signs", sign.rawValue))
      await phone.tap("signs-set")
      let warns = phone.drawn.parts == [.warning(Phrase("If you feel sleepy, don’t drive."))]
      #expect(warns == (sign == .sleepyByDay))
      #expect((phone.drawn.lead != nil) == (sign == .gasping))
    }
  }
}

@Suite struct HealthPageTests {
  @Test func theWordsPass() {
    #expect(WordCheck.findings(in: HealthWords.self).isEmpty)
  }

  @Test func theRobotFindsNothing() {
    let robot = Robot(Health.self)
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens.isEmpty)
  }

  @Test func theQuestionAboutTheirNightsComesOnce() {
    var now = Snapshot.standIn(People.insomnia)
    let nights = (0..<14).map { ago in
      NightRecord(
        night: now.night.adding(ago - 14, in: now.calendar), planned: nil, start: .onTime,
        end: .onTime, version: 1)
    }
    now.nights = Array(nights.dropFirst())
    #expect(!Health.shouldAskSigns(now))
    now.nights = nights
    #expect(Health.shouldAskSigns(now))
    now.situation = []
    #expect(!Health.shouldAskSigns(now))
    now.situation = .troubleSleeping
    var state = Health.State()
    for case .send(.own(let command)) in Health.tap(
      .tap("no-signs"), on: .healthSigns, &state, now)
    {
      let kept = now.own.keepHealth(command)
      #expect(kept)
    }
    #expect(!Health.shouldAskSigns(now))
  }

  // MARK: - Notes for a doctor

  static func notes() -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack)
    // Unlocked at 3:10, at 2:50 and at 6:59 am, and once a night too long ago to count.
    let times = [30: TimeOfDay(4), 20: .init(3, 10), 10: .init(2, 50), 1: .init(6, 59)]
    now.nights = (1...30).reversed().map { ago in
      let night = now.night.adding(-ago, in: now.calendar)
      let at = times[ago].flatMap { night.date(at: $0, in: now.calendar) }
      return NightRecord(
        night: night, planned: nil, start: .onTime, end: .onTime, unlocks: at == nil ? 0 : 1,
        version: 1, unlockedAt: [at].compactMap { $0 })
    }
    return now
  }

  @Test func theyHoldOnlyWhatIsSeenAndLeftIn() {
    let now = Self.notes()
    var state = Health.State()
    #expect(Health.value(of: .lateUnlocks, now)?.text == "2 of 28")
    _ = Health.tap(.toggle("fallsAsleep", false), on: .doctorNotes, &state, now)
    _ = Health.tap(.type("words", "  I wake at four. "), on: .doctorNotes, &state, now)
    let steps = Health.tap(.tap("share"), on: .doctorNotes, &state, now)
    #expect(
      steps == [
        .share(
          .notes([
            "Notes for your appointment",
            "Made with \(AppName.current), a phone app. \(AppName.current) can’t diagnose anything.",
            "Unlocked apps after 3:00\u{a0}am: 2 of 28", "In my words",
            "I wake at four.",
          ]))
      ])
    _ = Health.tap(.toggle("lateUnlocks", false), on: .doctorNotes, &state, now)
    _ = Health.tap(.type("words", " "), on: .doctorNotes, &state, now)
    #expect(Health.page(.doctorNotes, state, now).main?.enabled == false)
    #expect(Health.tap(.tap("share"), on: .doctorNotes, &state, now).isEmpty)
  }

  /// When they sleep stays hidden here too, for someone the plan hides it from.
  @Test func theySayNothingThatIsNotKnown() {
    var now = Snapshot.standIn(People.insomnia)
    now.facts = Facts()
    now.nights = []
    let page = Health.page(.doctorNotes, Health.State(), now)
    #expect(!page.parts.contains { if case .rows = $0 { true } else { false } })
  }

  @Test func whatTheyTickedIsGoneWhenThePageCloses() {
    let now = Snapshot.standIn()
    #expect(Health.start(.healthCheck, now) == Health.State())
  }

  @Test func anotherVersionsFileIsRead() throws {
    let kept = HealthKept()
    #expect(try JSONDecoder().decode(HealthKept.self, from: JSONEncoder().encode(kept)) == kept)
    var own = OwnState()
    #expect(!own.keepHealth(try OwnCommand("setup", kept)))
  }
}
