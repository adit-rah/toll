import Foundation
import PlanEngine
import Promises
import SleepRecord
import StandIns
import Synchronization
import Testing

/// What's read here is what the plan works out usual times from.
struct PlanTests {
  private final class Held: PlanStore {
    private let data = Mutex<Data?>(nil)
    func read() -> PlanStored { data.withLock { $0.map { .data($0) } ?? .nothing } }
    func write(_ new: Data) { data.withLock { $0 = new } }
    func delete() { data.withLock { $0 = nil } }
  }

  /// `count` nights of one person, up to the evening of 29 December.
  private func samples(_ person: Person, count: Int) -> [SleepSample] {
    let calendar = person.calendar
    let last = Night(year: 2026, month: 12, day: 28)
    return (0..<count).compactMap { back in
      let night = last.adding(-back, in: calendar)
      let later = night.isWeekend(in: calendar) ? person.weekendLater : 0
      guard
        let span = night.span(
          lock: person.asleep.adding(later), unlock: person.awake.adding(later), in: calendar)
      else { return nil }
      return asleep(span.lock, span.unlock, zone: person.timeZone)
    }
  }

  private func plan(_ person: Person, nights count: Int) async -> (Planner, Date) {
    let now = at(29, 18, zone: person.timeZone)
    let sleep = MadeUpSleep(
      Nights.read(
        samples(person, count: count), phone: stayed(person.timeZone, until: now), now: now))
    let planner = Planner(store: Held(), lock: StandInLock(person), calendar: { person.calendar })
    if let nights = await sleep.nights(at: now) { planner.read(nights: nights, at: now) }
    return (planner, now)
  }

  @Test(arguments: People.all)
  func everyMadeUpPersonsNightsReachThePlan(_ person: Person) async {
    let (planner, now) = await plan(person, nights: 20)
    #expect(planner.plan(at: now)?.from == .sleep(nights: 20))
  }

  @Test func theUsualTimesAreTheirs() async {
    let (planner, now) = await plan(People.losesTrack, nights: 20)
    let facts = planner.facts(at: now)
    #expect(facts.value(.asleep, at: now) == People.losesTrack.asleep)
    #expect(facts.value(.awake, at: now) == People.losesTrack.awake)
  }

  @Test func sixNightsAreNotEnoughToSay() async {
    let (planner, now) = await plan(People.losesTrack, nights: 6)
    #expect(planner.facts(at: now).value(.asleep, at: now) == nil)
  }
}
