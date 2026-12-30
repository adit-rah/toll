import Foundation
import Promises
import StandIns
import Testing

@testable import PlanEngine

/// A made-up person, the same for the same number.
private struct Made {
  var dice: Dice
  let asleep: Int
  let length: Int
  let spread: Int
  let missing: Int
  let follows: Int
  let troubled: Bool

  init(_ number: Int) {
    var dice = Dice(seed: UInt64(number))
    func roll(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &dice) }
    asleep = roll(0...9) == 0 ? roll(0...1439) : (roll(20 * 60...28 * 60)) % 1440
    length = roll(240...600)
    spread = roll(0...3) == 0 ? roll(60...300) : roll(0...45)
    missing = roll(0...2) == 0 ? roll(20...90) : roll(0...10)
    follows = roll(0...100)
    troubled = roll(0...5) == 0
    self.dice = dice
  }

  mutating func roll(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &dice) }
  mutating func chance(_ percent: Int) -> Bool { roll(1...100) <= percent }
}

/// Sixty days of one of them, checking after every call that nothing moved that shouldn't.
private func live(_ number: Int) async -> [PlanEvent] {
  var person = Made(number)
  let zones = ["America/Toronto", "Europe/London", "Asia/Kolkata", "Australia/Lord_Howe"]
  // Around both clock changes as often as not.
  let firsts = [(2027, 1, 3), (2027, 2, 21), (2027, 9, 26), (2027, 3, 21)]
  let first = firsts[number % firsts.count]
  let world = World(
    zone: zones[number / 4 % zones.count],
    first: Night(year: first.0, month: first.1, day: first.2))
  var nights: [SleepDay] = []
  var floor: Int?
  var handNight: Int?
  var shift = 0

  func night(_ day: Int) -> SleepDay {
    let asleep = TimeOfDay(
      minutes: person.asleep + shift + person.roll(-person.spread...person.spread))
    let wake = asleep.adding(person.length + person.roll(-30...30))
    return world.sleep(day, asleep, wake, from: number % 7 == 0 ? .steps : .sleep)
  }

  for day in -28..<0 where !person.chance(person.missing) { nights.append(night(day)) }
  world.planner.read(nights: nights, at: world.at(0, 12))
  var keepsUp = KeepsUp.allCases.filter { _ in person.chance(20) && !person.troubled }
  if person.troubled { keepsUp.append(.troubleSleeping) }
  _ = await world.planner.send(
    .told(question: PlanQuestion.keepsUp.rawValue, answers: keepsUp.map(\.rawValue)),
    at: world.at(0, 12))
  if person.troubled { await world.tell(.troubleHowOften, "often", at: world.at(0, 12)) }
  if await world.tell(.start, "yes", at: world.at(0, 13)) != .done {
    _ = await world.planner.send(
      .usualTimes(
        asleep: .init(minutes: person.asleep),
        awake: .init(minutes: person.asleep + person.length), weekend: false),
      at: world.at(0, 13))
  }

  /// Every night's lock, as minutes, and how long each is.
  func locks() -> [Int: UsualHours.Hours] { world.lock.usual()?.byWeekday ?? [:] }
  func expectUnmoved(_ before: [Int: UsualHours.Hours], _ what: String) {
    #expect(locks() == before, "person \(number): \(what) moved the lock")
  }

  floor = world.lockTime.map(\.minutes)
  for day in 0..<60 {
    if !person.chance(person.missing) { nights.append(night(day)) }
    world.record(day, held: person.chance(85), unlocks: person.chance(10) ? 1 : 0)
    let morning = world.at(day + 1, 10)
    let before = locks()
    world.planner.read(nights: nights, at: morning)
    _ = world.planner.plan(at: morning)
    _ = world.planner.facts(at: morning)
    _ = world.planner.questions(at: morning)
    if person.chance(5) {
      world.planner.calendarTimes(
        lastEnd: person.chance(50) ? world.at(day + 1, person.roll(18...23)) : nil,
        firstStart: world.at(day + 2, person.roll(4...10)), at: world.at(day + 1, 18))
    }
    await world.planner.settle(at: world.at(day + 1, 18))
    expectUnmoved(before, "looking")

    if person.chance(3) {
      let situation: Situation = [.newBaby, .hardTime, .ill, .away, .somethingBig][
        person.roll(0...4)]
      _ = await world.planner.send(.set(situation, person.chance(60)), at: morning)
      expectUnmoved(before, "a situation")
    }
    if person.chance(1) {
      await world.tell(.health, person.chance(50) ? "yes" : "no", at: morning)
      expectUnmoved(before, "a health answer")
    }

    let at = person.chance(20) ? world.at(day + 1, 18) : morning
    if let offer = world.planner.offer(at: at) {
      let troubled = world.planner.situation(at: at).contains(.troubleSleeping)
      let quiet = !world.planner.situation(at: at).intersection(Offers.silencing).isEmpty
      #expect(!quiet, "person \(number): offered \(offer.change) in a quiet situation")
      if let handNight, day - handNight < Numbers.handQuiet - 7 {
        Issue.record("person \(number): offered \(offer.change) after a change by hand")
      }
      if troubled {
        switch offer.change {
        case .earlier, .earlyStart, .clocksChange:
          Issue.record("person \(number): an earlier lock for trouble sleeping")
        default: break
        }
      }
      expectUnmoved(before, "an offer")
      let yes = person.chance(70)
      let answer = await world.planner.send(.answer(offer.id, yes: yes), at: at)
      if !yes || answer == .expired { expectUnmoved(before, "a no") }
      check(offer.change, before, locks())
      shift -= yes && offer.change.name == "earlier" ? 15 * person.follows / 100 : 0
    }

    if person.chance(2), let lock = world.lockTime {
      let new = lock.adding(person.roll(-3...3) * 15)
      _ = await world.planner.send(.setLine(.lock, new, ends: nil), at: at)
      if world.lockTime == new, new != lock {
        handNight = day + 1
        floor = new.minutes
      }
    }
  }

  func check(
    _ change: PlanChange, _ old: [Int: UsualHours.Hours], _ new: [Int: UsualHours.Hours]
  ) {
    for (weekday, held) in new {
      guard let was = old[weekday] else { continue }
      let earlier = held.lock.minutes(to: was.lock)
      let length = held.lock.forward(to: held.unlock)
      #expect((1...Numbers.longestLock).contains(length), "person \(number): \(length) minutes")
      if change.name != "goBack" {
        #expect(
          length >= Numbers.enoughLocked || length >= was.lock.forward(to: was.unlock),
          "person \(number): \(change) left \(length) minutes")
      }
      switch change {
      case .earlier:
        #expect(earlier == 0 || earlier == 15, "person \(number): \(change) moved \(earlier)")
        #expect(!held.lock.isInDay || was.lock.isInDay, "person \(number): into the day")
      case .lockSooner(let lock):
        // One yes to the time that was offered, from how long this person takes to fall asleep. Someone
        // asleep `laterBy` after the lock was set for is asked the other way round.
        #expect(earlier == 0 || held.lock == lock, "person \(number): \(change) moved elsewhere")
        #expect(
          (0...Numbers.laterBy).contains(earlier), "person \(number): \(change) moved \(earlier)")
        #expect(!held.lock.isInDay || was.lock.isInDay, "person \(number): into the day")
      default:
        #expect(earlier <= 0, "person \(number): \(change) moved the lock earlier")
      }
    }
    if case .earlier = change, let floor, let lock = world.lockTime {
      let total = lock.minutes(to: .init(minutes: floor))
      // The easy start's one step is on top of the 90.
      #expect(total <= Numbers.mostEarlier + 15, "person \(number): \(total) earlier in all")
    }
  }

  return world.planner.history()
}

struct AThousandPeople {
  @Test func sixtyDays() async {
    await withTaskGroup(of: Void.self) { group in
      for lane in 0..<4 {
        group.addTask {
          // About 100 on a branch; PEOPLE=1000 runs them all.
          let people = Int(ProcessInfo.processInfo.environment["PEOPLE"] ?? "") ?? 100
          for number in stride(from: lane, to: people, by: 4) { _ = await live(number) }
        }
      }
    }
  }

  @Test(arguments: [1, 2, 3, 36, 37, 70, 401, 999])
  func theSameDaysGiveTheSamePlan(_ number: Int) async {
    let one = await live(number)
    let two = await live(number)
    #expect(one == two)
  }
}
