import Foundation
import PlanEngine
import Promises
import SleepRecord
import StandIns
import Synchronization
import Testing

/// Good nights, damaged every way a record gets damaged. What the data doesn't show is unknown,
/// never short: the usual waking never moves earlier and falling asleep never later.
struct DamageTests {
  private final class Held: PlanStore {
    private let data = Mutex<Data?>(nil)
    func read() -> PlanStored { data.withLock { $0.map { .data($0) } ?? .nothing } }
    func write(_ new: Data) { data.withLock { $0 = new } }
    func delete() { data.withLock { $0 = nil } }
  }

  private struct Good {
    let asleep: Date
    let wake: Date
    let phoneInBed: Bool
  }

  private func good(_ person: Person, _ dice: inout Dice) -> [Good] {
    let calendar = person.calendar
    let last = Night(year: 2026, month: 12, day: 27)
    let inBed = Bool.random(using: &dice)
    return (0..<60).reversed().compactMap { back in
      let night = last.adding(-back, in: calendar)
      let later = night.isWeekend(in: calendar) ? person.weekendLater : 0
      let spread = -person.spread...person.spread
      guard
        let span = night.span(
          lock: person.asleep.adding(later + Int.random(in: spread, using: &dice)),
          unlock: person.awake.adding(later + Int.random(in: spread, using: &dice)),
          in: calendar)
      else { return nil }
      return Good(asleep: span.lock, wake: span.unlock, phoneInBed: inBed)
    }
  }

  private func samples(_ night: Good, _ person: Person, damage: Int, _ dice: inout Dice)
    -> [SleepSample]
  {
    // An hour and a half or more. Less than that, inside how their nights vary anyway, looks like
    // any other night.
    let hours = Double(Int.random(in: 90...300, using: &dice)) * 60
    let middle = night.asleep.addingTimeInterval(
      night.wake.timeIntervalSince(night.asleep) * Double.random(in: 0.2...0.8, using: &dice))
    var zone: String? = person.timeZone
    var pieces = [(night.asleep, night.wake)]
    switch damage {
    case 1: pieces = [(night.asleep, night.wake.addingTimeInterval(-hours))]
    case 2: pieces = [(night.asleep.addingTimeInterval(hours), night.wake)]
    case 3: pieces = [(night.asleep, middle), (middle.addingTimeInterval(hours), night.wake)]
    case 4: zone = nil
    case 5: return []
    default: break
    }
    var out = pieces.filter { $0.1 > $0.0 }.map { asleep($0.0, $0.1, zone: zone) }
    if night.phoneInBed {
      out.append(
        SleepSample(
          start: night.asleep.addingTimeInterval(-900), end: night.wake.addingTimeInterval(600),
          kind: .inBed, source: "phone"))
    }
    return out
  }

  private func usual(_ days: [SleepDay], _ person: Person, now: Date) -> Facts {
    let planner = Planner(store: Held(), lock: StandInLock(person), calendar: { person.calendar })
    planner.read(nights: days, at: now)
    return planner.facts(at: now)
  }

  @Test func damageNeverShortensTheUsualNight() {
    var dice = Dice(seed: 42)
    var said = 0
    var irregular = 0
    var moved = 0
    var worst = 0
    for trial in 0..<1000 {
      let person = People.all[trial % People.all.count]
      let now = at(29, 18, zone: person.timeZone)
      let nights = good(person, &dice)
      let share = Double.random(in: 0...0.5, using: &dice)
      // One trial in six is one kind of damage alone, the others mix them.
      let only = trial % 6
      var whole: [SleepSample] = []
      var broken: [SleepSample] = []
      var missing: [SleepSample] = []
      // Most of one kind of night cut the same way, with nothing else saying so, looks like how
      // those nights go. Such a trial can't be asked anything.
      var hit = [false: 0, true: 0]
      var all = [false: 0, true: 0]
      for night in nights {
        whole += samples(night, person, damage: 0, &dice)
        let damaged = Double.random(in: 0...1, using: &dice) < share
        let kind = only == 0 ? Int.random(in: 1...5, using: &dice) : only
        let weekend = Night(containing: night.asleep, in: person.calendar)
          .isWeekend(in: person.calendar)
        all[weekend, default: 0] += 1
        if damaged && kind != 4 { hit[weekend, default: 0] += 1 }
        broken += samples(night, person, damage: damaged ? kind : 0, &dice)
        // A zone nobody named takes no sleep away, so such a night isn't one to go without.
        if !damaged || kind == 4 { missing += samples(night, person, damage: 0, &dice) }
      }
      let phone = stayed(person.timeZone, until: now)
      let before = usual(Nights.read(whole, phone: phone, now: now), person, now: now)
      let after = usual(Nights.read(broken, phone: phone, now: now), person, now: now)
      if [false, true].contains(where: { hit[$0, default: 0] * 5 > all[$0, default: 0] * 2 }) {
        continue
      }
      let gone = usual(Nights.read(missing, phone: phone, now: now), person, now: now)
      // Someone whose nights vary by an hour or more: a cut night can be like any other of theirs,
      // so it can only be asked that it rarely matters.
      if person.spread > 35 {
        for key in [FactKey<TimeOfDay>.awake, .asleep] {
          if let was = before.value(key, at: now), let new = after.value(key, at: now) {
            irregular += 1
            let shorter =
              key.id == FactKey<TimeOfDay>.awake.id ? new.minutes(to: was) : was.minutes(to: new)
            if shorter > 20 { moved += 1 }
            worst = max(worst, shorter)
          }
        }
        continue
      }
      // A middle value of fewer nights moves a little by itself, by one of the plan's 10-minute
      // steps more for someone whose nights vary 20 minutes or more.
      let room = person.spread < 20 ? 15 : 20
      for (base, limit) in [(before, room), (gone, 15)] {
        for key in [FactKey<TimeOfDay>.awake, .awakeWeekend] {
          if let was = base.value(key, at: now), let new = after.value(key, at: now) {
            said += 1
            #expect(
              was.minutes(to: new) >= -limit, "trial \(trial) \(person.id) wakes \(new) \(was)")
          }
        }
        for key in [FactKey<TimeOfDay>.asleep, .asleepWeekend] {
          if let was = base.value(key, at: now), let new = after.value(key, at: now) {
            #expect(
              was.minutes(to: new) <= limit, "trial \(trial) \(person.id) sleeps \(new) \(was)")
          }
        }
      }
    }
    // It isn't kept by saying nothing.
    #expect(said > 1000)
    #expect(irregular > 100 && moved * 10 < irregular)
    #expect(worst <= 70, "\(worst)")
  }

  @Test func nightsNobodyKnowsLeaveThePlanToAsk() {
    let now = at(29, 18)
    let watchOff = (1...28).flatMap { day in
      [
        asleep(at(day, 23, month: 11), at(day + 1, 3, month: 11)),
        SleepSample(
          start: at(day, 23, month: 11), end: at(day + 1, 7, month: 11), kind: .inBed,
          source: "phone"),
      ]
    }
    #expect(read(watchOff, now: now).isEmpty)
  }

  @Test func anEveningNapIsNotTheNight() {
    let nap = [asleep(at(10, 19), at(10, 20, 40)), asleep(at(10, 23), at(11, 7))]
    #expect(read(nap) == [day(at(10, 23), at(11, 7))])
    let back = [asleep(at(10, 23), at(11, 5)), asleep(at(11, 7, 30), at(11, 8))]
    #expect(read(back) == [day(at(10, 23), at(11, 8))])
  }
}
