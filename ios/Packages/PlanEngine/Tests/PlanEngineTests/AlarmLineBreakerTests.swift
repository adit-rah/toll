import Foundation
import Promises
import Synchronization
import Testing

@testable import PlanEngine

/// The alarm's line in the plan, on nights that are different. Each test states a promise, and fails
/// while it doesn't hold.
struct AlarmLineBreakerTests {
  /// A lock that does what's asked of tonight, and can skip it.
  private final class NightLock: LockPart {
    private struct Kept {
      var usual = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))
      var tonight: Span?
      var skipped: Night?
    }
    private let kept = Mutex(Kept())
    private let calendar: Calendar
    init(_ calendar: Calendar) { self.calendar = calendar }

    func status(at now: Date) -> LockStatus {
      let kept = kept.withLock { $0 }
      let night = Night(containing: now, in: calendar)
      let nights = [-1, 0, 1].map { night.adding($0, in: calendar) }
      let spans = nights.compactMap { night -> Span? in
        if night == kept.skipped { return nil }
        if let span = kept.tonight, Night(containing: span.lock, in: calendar) == night {
          return span
        }
        return kept.usual.byWeekday[night.weekday(in: calendar)].flatMap {
          night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
        }
      }
      return LockStatus(
        .open, span: spans.first { $0.unlock > now }, apps: 6, unlocksLeft: 3, version: 1)
    }
    func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
    func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
      kept.withLock {
        switch command {
        case .tonight(let span): $0.tonight = span
        case .skipTonight: $0.skipped = Night(containing: now, in: calendar)
        case .setUsual(let hours): $0.usual = hours
        default: break
        }
      }
      return .done(status(at: now))
    }
    func usual() -> UsualHours? { kept.withLock { $0.usual } }
    func nights() -> [NightRecord] { [] }
    func rules() -> NightRules { .init() }
    func daytime() -> [DaytimeLock] { [] }
    func places() -> [SavedPlace] { [] }
  }

  private let world = World()
  private let lock: NightLock
  private let planner: Planner

  init() {
    let calendar = world.calendar
    lock = NightLock(calendar)
    planner = Planner(store: FakeStore.answered(), lock: lock, calendar: { calendar })
  }

  private func alarm(_ day: Int) -> Date? {
    planner.tonight(world.night(day))?.lines.first { $0.line.kind == .alarm }?.at
  }

  /// "Lock at 10:40 pm and wake at 6:30 am?", and they say yes.
  private func agreeToAnEarlyStart() async throws {
    let now = world.at(2, 18)
    planner.calendarTimes(lastEnd: nil, firstStart: world.at(3, 7, 30), at: now)
    let offer = try #require(planner.offer(at: now))
    #expect(planner.words(for: offer, name: "Name", at: now).title.text.contains("wake at 6:30"))
    #expect(await planner.send(.answer(offer.id, yes: true), at: now) == .done)
  }

  private func setUp(_ command: PlanCommand) async {
    _ = await planner.send(
      .usualTimes(asleep: .init(23, 40), awake: .init(7), weekend: false), at: world.at(0, 13))
    _ = await planner.send(command, at: world.at(0, 14))
  }

  /// The alarm's own page always sets a time, so this is everyone who chose one there.
  @Test func anEarlyStartWakesSomeoneWhoChoseTheirAlarm() async throws {
    await setUp(.setLine(.alarm, .init(7), ends: nil))
    try await agreeToAnEarlyStart()
    #expect(alarm(2) == world.at(3, 6, 30))
  }

  /// Skipping the lock never changes the alarm. The early start is still at 7:30 am.
  @Test func skippingTheLockKeepsTheEarlyAlarm() async throws {
    await setUp(.add(.alarm))
    try await agreeToAnEarlyStart()
    #expect(alarm(2) == world.at(3, 6, 30))
    _ = await lock.send(.skipTonight, at: world.at(2, 20))
    #expect(alarm(2) == world.at(3, 6, 30))
  }

  /// In a hard time or on shifts the plan hides its lines. A time chosen for the alarm is either taken
  /// or refused, and never dropped with a "done".
  @Test(arguments: [Situation.hardTime, .newBaby, .shifts, .justTheLock])
  func aChosenAlarmIsNeverDropped(_ situation: Situation) async {
    await setUp(.setLine(.alarm, .init(7), ends: nil))
    let now = world.at(1, 18)
    _ = await planner.send(.set(situation, true), at: now)
    let answer = await planner.send(.setLine(.alarm, .init(5, 30), ends: nil), at: now)
    let time = planner.plan(at: now)?.line(.alarm)?.time
    #expect(answer != .done || time == .init(5, 30), "\(answer), \(String(describing: time))")
  }
}
