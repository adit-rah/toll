import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Every field of what's saved, set to something it doesn't start as, comes back from the file. A
/// new field that isn't filled here fails, so it can't be left unread.
@Suite struct EveryFieldTests {
  private let night = Night(year: 2027, month: 1, day: 4)
  private let time = TimeOfDay(21, 45)
  private let date = Date(timeIntervalSince1970: 1_800_000_000)

  private var answers: Answers {
    var a = Answers()
    a.keepsUp = [.losesTrack]
    (a.troubleOften, a.health, a.sleepyByDay, a.justTheLock) = (true, true, true, true)
    (a.under18, a.alarm, a.outside, a.lieAwake) = (true, true, true, true)
    (a.sleepsInDay, a.easyStart, a.wantsMore, a.enough) = (true, true, true, true)
    (a.awakeStops, a.monthlyReviews, a.saidAfternoons) = (true, true, true)
    (a.coffee, a.bedTime) = (.morning, time)
    return a
  }

  private var moves: State.Moves {
    var m = State.Moves()
    (m.earlier, m.steps, m.wentBack, m.saidAsFar) = (15, 2, true, true)
    (m.baseAsleep, m.baseLock, m.reference, m.backTo) = (time, time, time, time)
    m.holdUntil = night
    m.sooner = .init(steps: 2, answer: "longer")
    m.verdict = .init(review: night, failed: true, holding: true)
    return m
  }

  private var waits: State.Waits {
    var w = State.Waits()
    (w.quietUntil, w.lockByHand, w.wakeByHand, w.lastChange) = (night, night, night, night)
    (w.answered, w.helping, w.reviewed, w.unlockedAsked) = (night, night, night, night)
    (w.askedWeekend, w.steadyMornings) = (true, true)
    w.kept = ["earlier": night]
    w.declined = ["lateEvent": night]
    w.handLock = time
    w.lateNo = .init(night: night, lock: date, times: 2)
    w.awake = [.init(review: night, yes: true)]
    return w
  }

  private var state: State {
    var s = State()
    s.answers = answers
    s.moves = moves
    s.waits = waits
    s.typed = .init(
      week: .init(asleep: time, awake: time), weekend: .init(asleep: time, awake: time))
    s.lockTimes = UsualHours(every: .init(lock: time, unlock: time))
    s.earlyWake = .init(night: night, time: time, agreed: date)
    s.days = [SleepDay(asleep: date, wake: date + 3600, zone: "America/Toronto", from: .sleep)]
    s.situations = [.init(raw: Situation.ill.rawValue, from: night, to: night)]
    s.own = ["dimLights": .init(time: time, ends: time)]
    (s.removed, s.added) = ([.dimLights], [.lastCoffee])
    s.history = [.init(at: date, what: .added(.lastCoffee), before: time, after: time)]
    (s.started, s.zoneChanged, s.sentEarlier, s.since, s.forgotLast) = (
      night, night, night, night, night
    )
    s.zone = "America/Toronto"
    s.event = .init(night: night, lastEnd: date, firstStart: date)
    s.tonight = .init(night: night, change: .lateEvent(lock: date))
    s.clocks = .init(night: night, minutes: 60)
    s.testRunning = true
    s.big = ComingUp(first: night, last: night)
    s.busy = .init(until: night, off: true, days: 4)
    s.testHides = ["lastCoffee": [night]]
    s.testTimes = ["dimLights": [.init(night: night, at: .init(22, 0))]]
    s.long = LongLook(
      nights: [.init(night: night, minutes: 400)],
      found: TwelveWeeks(.longer, before: 400, after: 425), began: night, closed: true)
    s.working = .init(
      shifts: Shifts(
        byWeekday: [1: .night], times: [.night: .init(asleep: time, awake: time)],
        askEachDay: true),
      before: UsualHours(every: .init(lock: time, unlock: time)))
    s.ramadan = .init(
      times: Ramadan(
        first: night, suhoor: time, backToSleep: time, up: time, lock: time,
        secondLockName: "x"),
      before: UsualHours(every: .init(lock: time, unlock: time)), onTheLock: true)
    s.forgotAt = date
    s.unsure = [.health]
    return s
  }

  /// The names of what's still as it starts.
  private func untouched(_ value: Any, _ start: Any) -> [String] {
    zip(Mirror(reflecting: value).children, Mirror(reflecting: start).children)
      .filter { "\($0.value)" == "\($1.value)" }.compactMap { $0.0.label }
  }

  @Test func everyFieldIsFilled() {
    #expect(untouched(state, State()) == ["schema"])
    #expect(untouched(answers, Answers()) == [])
    #expect(untouched(moves, State.Moves()) == [])
    #expect(untouched(waits, State.Waits()) == [])
  }

  @Test func everyFieldComesBack() throws {
    let saved = state
    let data = try #require(saved.encoded)
    #expect(try JSONDecoder().decode(State.self, from: data) == saved)
  }
}
