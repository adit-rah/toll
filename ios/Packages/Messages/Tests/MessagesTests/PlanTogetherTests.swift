import Foundation
import PlanEngine
import Promises
import StandIns
import Synchronization
import Testing

@testable import Messages

/// The real plan and the real messages, on the health question's four answers.
struct PlanTogetherTests {
  private static let person = People.losesTrack
  private static let first = Night(year: 2027, month: 1, day: 3)

  private static func at(_ day: Int, _ time: TimeOfDay) -> Date {
    let night = first.adding(day, in: person.calendar)
    return night.date(at: time, in: person.calendar) ?? .distantPast
  }

  /// A week of kept nights after 4 weeks of sleeping at 12:40, so the next thing is an earlier lock.
  private static func planner(told answer: String?) async -> (Planner, Lock) {
    let calendar = person.calendar
    let sleep = (-28..<0).map { day in
      SleepDay(
        asleep: at(day + 1, .init(0, 40)), wake: at(day + 1, .init(7)),
        zone: calendar.timeZone.identifier, from: .sleep)
    }
    let lock = Lock()
    let planner = Planner(store: Store(), lock: lock, calendar: { calendar })
    let start = at(0, .init(13))
    planner.read(nights: sleep, at: start)
    _ = await planner.send(.told(question: "keepsUp", answers: []), at: start)
    _ = await planner.send(.told(question: "start", answers: ["yes"]), at: start)
    for day in 0..<7 { lock.record(first.adding(day, in: calendar), calendar) }
    if let answer {
      _ = await planner.send(.told(question: "health", answers: [answer]), at: at(7, .init(9)))
    }
    return (planner, lock)
  }

  @Test(arguments: [nil, "no", "yes", "skip"] as [String?])
  func thePlanAndTheMessagesNeverDisagree(_ answer: String?) async {
    let (planner, lock) = await Self.planner(told: answer)
    let now = Self.at(7, .init(10))
    let clear = answer == "no"
    #expect(planner.healthAnswer().mayOfferEarlierNapOrTest == clear)

    var history = History()
    history.started = Night(year: 2026, month: 11, day: 1)
    let calendar = Self.person.calendar
    let messages = Messenger(
      appName: name, plan: planner, history: history, calendar: { calendar })
    var snapshot = phone(Self.person, at: now)
    snapshot.usual = lock.usual()
    snapshot.offer = planner.offer(at: now)
    snapshot.situation = planner.situation(at: now)
    snapshot.facts = planner.facts(at: now)
    snapshot.plan = planner.plan(at: now)
    snapshot.tonight = planner.tonight(Night(containing: now, in: calendar))

    var planOffers = false
    if case .earlier = snapshot.offer?.change { planOffers = true }
    #expect(planOffers == clear, "the plan offers \(String(describing: snapshot.offer?.change))")
    let said = messages.approved(Recipe.earlierOffer, messages.context(snapshot))
    #expect((said != nil) == clear, "the messages: \(said?.message.title.text ?? "nothing")")
    let asked = messages.question(for: snapshot)?.message.id
    #expect((asked == "ask-health") == (answer == nil), "asked \(asked ?? "nothing")")

    // Handed an offer the plan never made, and every other recipe: still nothing it rules out.
    snapshot.offer = PlanOffer(
      id: UUID(), change: .earlier(lock: .init(22, 45)), ends: now.addingTimeInterval(3_600))
    for recipe in Recipe.all where !clear {
      let topics = messages.approved(recipe, messages.context(snapshot))?.message.topics ?? []
      #expect(topics.isDisjoint(with: Messenger.needsHealth), "\(recipe.id)")
    }
  }

  /// The answers that make someone "just the lock", or hide their sleep times, or stop changes.
  /// "Skip", or anything but "None of these", counts as a yes to the health question.
  @Test(arguments: [
    ("under18", ["yes"], Situation.justTheLock),
    ("troubleHowOften", ["often"], .justTheLock),
    ("keepsUp", ["troubleSleeping"], .troubleSleeping),
    ("health", ["yes"], .healthCaution),
    ("health", ["skip"], .healthCaution),
    ("health", ["notSure"], .healthCaution),
  ])
  func theAnswerPutsThemThere(_ question: String, _ answers: [String], _ expected: Situation) async
  {
    let (planner, _) = await Self.planner(told: nil)
    _ = await planner.send(.told(question: question, answers: answers), at: Self.at(7, .init(9)))
    #expect(planner.situation(at: Self.at(7, .init(10))).contains(expected))
  }
}

/// The plan's file, held in memory.
private final class Store: PlanStore {
  private let kept = Mutex(PlanStored.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// A lock that keeps the hours it's sent and the nights it's given.
private final class Lock: LockPart {
  private let kept = Mutex((usual: UsualHours?.none, records: [NightRecord]()))

  func record(_ night: Night, _ calendar: Calendar) {
    kept.withLock {
      guard let hours = $0.usual?.byWeekday[night.weekday(in: calendar)],
        let span = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
      else { return }
      $0.records.append(
        .init(night: night, planned: span, start: .onTime, end: .onTime, unlocks: 0, version: 1))
    }
  }

  func status(at now: Date) -> LockStatus {
    LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .setUsual(let hours) = command { kept.withLock { $0.usual = hours } }
    return .done(status(at: now))
  }
  func nights() -> [NightRecord] { kept.withLock { $0.records } }
  func usual() -> UsualHours? { kept.withLock { $0.usual } }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}
