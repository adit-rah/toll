import Foundation
import Promises
import Synchronization
import Testing

@testable import PlanEngine

/// The phone's clock, which a trip changes.
private final class Zone: Sendable {
  private let held: Mutex<Calendar>
  init(_ calendar: Calendar) { held = Mutex(calendar) }
  var calendar: Calendar {
    get { held.withLock { $0 } }
    set { held.withLock { $0 = newValue } }
  }
}

private func counting(_ zone: String) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

private let zones = [
  "America/Toronto", "Europe/London", "Australia/Lord_Howe", "Asia/Kolkata", "Pacific/Auckland",
]

private let changes: [Situation] = [.newBaby, .hardTime, .ill, .away, .somethingBig]

private struct Walk {
  var dice: YearDice
  let zone: Zone
  let lock = FakeLock()
  let planner: Planner
  let first: Night
  var on: Set<Int> = []
  var bigUntil: Night?
  var restsUntil: Night?
  var faults: [String] = []
  var days = 0

  init(_ number: Int) {
    // Half live through the spring's clock changes and half through the autumn's.
    first = Night(
      year: 2027, month: number.isMultiple(of: 2) ? 1 : 8, day: number.isMultiple(of: 2) ? 3 : 29)
    var dice = YearDice(seed: UInt64(number) &+ 7)
    let calendar = counting(zones[Int.random(in: 0..<zones.count, using: &dice)])
    let zone = Zone(calendar)
    self.dice = dice
    self.zone = zone
    lock.keepTime(calendar)
    planner = Planner(store: FakeStore.answered(), lock: lock, calendar: { zone.calendar })
  }

  mutating func roll(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &dice) }
  mutating func chance(_ percent: Int) -> Bool { roll(1...100) <= percent }

  var calendar: Calendar { zone.calendar }

  func at(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    Clock.date(day: first.adding(day, in: calendar), at: .init(hour, minute), in: calendar)
      ?? .distantPast
  }

  func covers(_ night: Night) -> Bool { !on.isEmpty || bigUntil.map { night < $0 } == true }

  mutating func setUp() async {
    let now = at(0, 13, 0)
    let asleep = TimeOfDay(minutes: roll(22 * 60...25 * 60) % 1440)
    let awake = TimeOfDay(minutes: roll(6 * 60...8 * 60))
    _ = await planner.send(.told(question: PlanQuestion.keepsUp.rawValue, answers: []), at: now)
    _ = await planner.send(
      .usualTimes(asleep: asleep, awake: awake, weekend: false), at: now)
  }

  /// Something starts, ends, or nothing: at any hour, 2 am and a shut lock included.
  mutating func change(at now: Date) async {
    let night = Night(containing: now, in: calendar)
    guard chance(14) else { return }
    let which = changes[roll(0...changes.count - 1)]
    if which == .somethingBig {
      if bigUntil.map({ night < $0 }) == true, chance(50) {
        _ = await planner.send(.set(which, false), at: now)
        bigUntil = nil
        rest(from: night)
      } else {
        let start = night.adding(roll(1...20), in: calendar)
        if await planner.send(.comingUp(first: start, last: start), at: now) == .done {
          bigUntil = start
        }
      }
    } else if on.contains(which.rawValue) {
      // Now and then one is left on for months.
      guard chance(60) else { return }
      _ = await planner.send(.set(which, false), at: now)
      on.remove(which.rawValue)
      rest(from: night)
    } else {
      _ = await planner.send(.set(which, true), at: now)
      on.insert(which.rawValue)
    }
  }

  mutating func rest(from night: Night) {
    let until = night.adding(Numbers.afterSituation, in: calendar)
    restsUntil = restsUntil.map { max($0, until) } ?? until
  }

  mutating func events(on day: Int, at now: Date) async {
    // Moved or deleted since the last look, late, early, across midnight, or none.
    let end = chance(50) ? now.addingTimeInterval(Double(roll(60...780) * 60)) : nil
    let start = chance(50) ? at(day + 1, roll(5...9), roll(0...59)) : nil
    planner.calendarTimes(lastEnd: end, firstStart: start, at: now)
    guard let offer = planner.offer(at: now) else { return }
    if chance(60) { _ = await planner.send(.answer(offer.id, yes: chance(60)), at: now) }
  }

  mutating func look(_ day: Int, at now: Date, _ number: Int) async {
    let sent = lock.sent.count
    await planner.settle(at: now)
    if covers(Night(containing: now, in: calendar)),
      lock.sent.dropFirst(sent).contains(where: { $0 != .useUsualTonight })
    {
      faults.append("person \(number) day \(day): the plan moved the lock by itself")
    }
    let calendar = calendar
    let night = Night(containing: now, in: calendar)
    if let until = bigUntil, night >= until {
      bigUntil = nil
      rest(from: until)
    }
    let here = "person \(number) day \(day) \(night.month)/\(night.day)"
    guard let usual = lock.usual(), usual.byWeekday.count == 7 else {
      faults.append("\(here): no times on the lock")
      return
    }
    let status = lock.status(at: now)
    guard let span = status.span, span.unlock > now, span.unlock > span.lock,
      span.unlock.timeIntervalSince(span.lock) <= 16 * 3600
    else {
      faults.append("\(here): no next night")
      return
    }
    // What the app says of a night is what the lock will do.
    let shut = Night(containing: span.lock, in: calendar)
    for which in [shut, shut.adding(1, in: calendar)] {
      guard let shown = planner.tonight(which),
        let hours = usual.byWeekday[which.weekday(in: calendar)],
        let plain = which.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
      else {
        faults.append("\(here): nothing shown for a night")
        continue
      }
      let will = which == shut ? span : plain
      let lockShown = shown.lines.first { $0.line.kind == .lock }?.at
      let unlockShown = shown.lines.first { $0.line.kind == .unlock }?.at
      // A yes to clocks going forward moves later nights before the lock is told.
      if case .clocksChange = shown.change { continue }
      if lockShown != will.lock || unlockShown != will.unlock {
        faults.append("\(here): shown \(String(describing: lockShown)), lock \(will.lock)")
      }
    }
    let rests = restsUntil.map { night < $0 } == true
    if covers(night) || rests, let offer = planner.offer(at: now) {
      faults.append(
        "\(here): \(covers(night) ? "during" : "the week after") offers \(offer.change.name)")
    }
  }

  mutating func live(_ number: Int, for count: Int) async {
    await setUp()
    let before = planner.plan(at: at(0, 14, 0))?.lines.map {
      "\($0.kind) \($0.time?.minutes ?? -1)"
    }
    var moved = false
    for day in 1...count {
      days += 1
      if chance(2) {
        zone.calendar = counting(zones[roll(0...zones.count - 1)])
        lock.keepTime(zone.calendar)
      }
      for hour in [2, 13, 20, 23] {
        // 2 am of this day's evening is on the next date.
        let now = hour == 2 ? at(day, 2, 0) : at(day, hour, roll(0...59))
        let held = lock.usual()
        await change(at: now)
        if lock.usual() != held {
          faults.append("person \(number) day \(day): a change moved the lock")
        }
        if hour == 13 || hour == 20, chance(30) {
          let usual = lock.usual()
          await events(on: day, at: now)
          if lock.usual() != usual { moved = true }
        }
        await look(day, at: now, number)
      }
    }
    let end = at(count + 1, 14, 0)
    for raw in on { _ = await planner.send(.set(Situation(rawValue: raw), false), at: end) }
    _ = await planner.send(.set(.somethingBig, false), at: end)
    let after = planner.plan(at: at(count + 2, 14, 0))?.lines.map {
      "\($0.kind) \($0.time?.minutes ?? -1)"
    }
    if !moved, after != before {
      faults.append("person \(number): the old plan isn't back: \(before ?? []) → \(after ?? [])")
    }
  }
}

/// A made-up year of new babies, hard times, illness, trips, big days, clocks and calendar events.
struct YearTests {
  @Test func aYearOfChanges() async {
    let people = Int(ProcessInfo.processInfo.environment["PEOPLE"] ?? "") ?? 200
    let found = await withTaskGroup(of: (Int, [String]).self) { group in
      for number in 0..<people {
        group.addTask {
          var walk = Walk(number)
          await walk.live(number, for: 120)
          return (walk.days, walk.faults)
        }
      }
      var days = 0
      var faults: [String] = []
      for await one in group {
        days += one.0
        faults += one.1
      }
      return (days, faults)
    }
    #expect(found.0 == people * 120)
    #expect(found.1.isEmpty, "\(found.1.count) faults, first: \(found.1.sorted().prefix(8))")
  }
}

private struct YearDice: RandomNumberGenerator {
  var state: UInt64
  init(seed: UInt64) { state = seed }

  mutating func next() -> UInt64 {
    state &+= 0x9e37_79b9_7f4a_7c15
    var z = state
    z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
    z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
    return z ^ (z >> 31)
  }
}
