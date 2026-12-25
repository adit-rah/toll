import Foundation
import Promises
import Testing

@testable import PlanEngine

private struct Dice {
  var state: UInt64
  mutating func roll(_ range: ClosedRange<Int>) -> Int {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return range.lowerBound + Int((state >> 33) % UInt64(range.count))
  }
  mutating func chance(_ percent: Int) -> Bool { roll(1...100) <= percent }
}

/// 120 days across a clock change, with random yes and no. Returns what went wrong.
private func liveLong(_ number: Int) async -> [String] {
  var dice = Dice(state: UInt64(number) &* 2_654_435_761 &+ 11)
  let world = World(
    first: Night(year: 2027, month: dice.chance(50) ? 1 : 9, day: 3))
  var wrong: [String] = []
  let day = dice.chance(10)
  let asleep = TimeOfDay(
    minutes: (day ? 9 * 60 : 21 * 60) + dice.roll(0...24) * 10 + (day ? 0 : 30))
  let slept = dice.roll(30...54) * 10
  let wake = asleep.adding(slept)
  let later = dice.chance(50) ? dice.roll(0...18) * 10 : 0
  let lieIn = dice.chance(50) ? dice.roll(0...18) * 10 : later
  let measured = dice.chance(60)
  let follows = dice.roll(0...100)
  var shift = 0
  func night(_ d: Int) -> SleepDay {
    let weekend = world.isWeekend(d)
    let from = asleep.adding((weekend ? later : 0) - shift + dice.roll(-2...2) * 10)
    let to = wake.adding((weekend ? lieIn : 0) + dice.roll(-2...2) * 10)
    return world.sleep(d, from, to)
  }
  var nights: [SleepDay] = []
  let start = world.at(0, 13)
  if day { await world.tell(.sleepsInDay, "yes", at: start) }
  if dice.chance(30) { await world.tell(.wakes, "alarm", at: start) }
  if dice.chance(30) {
    _ = await world.planner.send(
      .told(question: "keepsUp", answers: [KeepsUp.notSleepyYet.rawValue]), at: start)
  }
  if dice.chance(20) { await world.tell(.wantsMore, "yes", at: start) }
  if measured {
    nights = (-28..<0).map { night($0) }
    world.planner.read(nights: nights, at: start)
    await world.tell(.start, "yes", at: start)
  } else {
    _ = await world.planner.send(
      .usualTimes(asleep: asleep, awake: wake, weekend: false), at: start)
    if later > 0 || lieIn > 0 {
      _ = await world.planner.send(
        .usualTimes(asleep: asleep.adding(later), awake: wake.adding(lieIn), weekend: true),
        at: start)
    }
  }
  guard let first = world.lock.usual()?.byWeekday else { return [] }
  for d in 0..<120 {
    world.record(d, held: dice.chance(92))
    if measured {
      nights.append(night(d))
      world.planner.read(nights: nights, at: world.at(d + 1, 10))
    }
    let now = world.at(d + 1, dice.chance(30) ? 18 : 10)
    if world.planner.questions(at: now).contains(.sooner) {
      await world.tell(.sooner, dice.chance(50) ? "sooner" : "same", at: now)
    }
    if dice.chance(5) {
      world.planner.calendarTimes(
        lastEnd: dice.chance(50) ? world.at(d + 1, dice.roll(20...23), 30) : nil,
        firstStart: dice.chance(50) ? world.at(d + 2, dice.roll(5...10)) : nil, at: now)
    }
    if let offer = world.planner.offer(at: now), let old = world.lock.usual()?.byWeekday {
      let facts = world.planner.facts(at: now)
      let yes = dice.chance(60)
      _ = await world.planner.send(.answer(offer.id, yes: yes), at: now)
      if yes, offer.change.name == "earlier" { shift += 15 * follows / 100 }
      if !offer.change.isTonightOnly, let new = world.lock.usual()?.byWeekday {
        for (weekday, held) in new {
          guard let was = old[weekday] else { continue }
          let weekend = weekday >= 6
          let from = (weekend ? facts[.asleepWeekend]?.value : nil) ?? facts[.asleep]?.value
          let to = (weekend ? facts[.awakeWeekend]?.value : nil) ?? facts[.awake]?.value
          let usual = from.flatMap { a in to.map { a.forward(to: $0) } } ?? 0
          var floor = min(max(420, usual), was.lock.forward(to: was.unlock))
          if offer.change.name == "goBack", let own = first[weekday] {
            floor = min(420, own.lock.forward(to: own.unlock))
          }
          let length = held.lock.forward(to: held.unlock)
          if length < floor || length > 14 * 60 {
            wrong.append(
              "\(number) day \(d) \(offer.change.name) weekday \(weekday): \(length) < \(floor)")
          }
        }
      }
    }
    await world.planner.settle(at: world.at(d + 1, 18))
    if let tonight = world.planner.tonight(world.night(d + 1)),
      let lock = tonight.lines.first(where: { $0.line.kind == .lock })?.at,
      let unlock = tonight.lines.first(where: { $0.line.kind == .unlock })?.at
    {
      if unlock <= lock { wrong.append("\(number) day \(d): unlock before lock") }
      for line in tonight.lines {
        let morning = [.alarm, .goOutside, .unlock].contains(line.line.kind)
        if morning
          ? line.at < unlock || line.at > unlock.addingTimeInterval(3 * 3600) : line.at > lock
        {
          wrong.append("\(number) day \(d): \(line.line.kind) out of order")
        }
      }
    }
  }
  return wrong
}

struct BreakerTests2 {
  @Test func manyPeopleNeverGetAShortNight() async {
    let wrong = await withTaskGroup(of: [String].self) { group in
      for lane in 0..<4 {
        group.addTask {
          var out: [String] = []
          for number in stride(
            from: lane, to: Int(ProcessInfo.processInfo.environment["PEOPLE"] ?? "") ?? 100, by: 4)
          { out += await liveLong(number) }
          return out
        }
      }
      return await group.reduce(into: []) { $0 += $1 }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.sorted().prefix(12))")
  }
}

private func typed(_ lock: FakeLock = FakeLock()) async -> World {
  let world = World(lock: lock)
  _ = await world.planner.send(
    .usualTimes(asleep: .init(23, 40), awake: .init(7), weekend: false), at: world.at(0, 13))
  return world
}

struct SecondLook {
  /// An alarm set by hand before the unlock time still rings the same morning, not a day later.
  @Test func tonightsAlarmIsOnTonightsMorning() async throws {
    let world = await typed()
    _ = await world.planner.send(.setLine(.alarm, .init(6, 30), ends: nil), at: world.at(0, 14))
    let tonight = try #require(world.planner.tonight(world.night(2)))
    let alarm = try #require(tonight.lines.first { $0.line.kind == .alarm })
    #expect(alarm.at == world.at(3, 6, 30))
  }

  @Test func troubleSleepingAfterAYesStopsTheClockSteps() async throws {
    let world = World(first: Night(year: 2027, month: 3, day: 7))
    _ = await world.setUp()
    let offer = try #require(world.planner.offer(at: world.at(1, 18)))
    _ = await world.planner.send(.answer(offer.id, yes: true), at: world.at(1, 18))
    _ = await world.planner.send(.set(.troubleSleeping, true), at: world.at(2, 12))
    let sent = world.lock.sent.count
    for day in 3...6 { await world.planner.settle(at: world.at(day, 18)) }
    #expect(world.lock.sent.count == sent)
  }

  /// Weekends: asleep 10 minutes later, up 2 hours later.
  @Test func theWeekendQuestionNamesNoHourThatIsNotThere() async throws {
    let world = World()
    func night(_ day: Int) -> SleepDay {
      world.isWeekend(day)
        ? world.sleep(day, .init(23, 50), .init(9)) : world.sleep(day, .init(23, 40), .init(7))
    }
    var nights = (-28..<0).map(night)
    world.planner.read(nights: nights, at: world.at(0, 13))
    await world.tell(.start, "yes", at: world.at(0, 13))
    world.lock.change(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7))))
    for day in 0..<21 {
      world.record(day)
      nights.append(night(day))
    }
    let now = world.at(21, 10)
    world.planner.read(nights: nights, at: now)
    let offer = try #require(world.planner.offer(at: now))
    let words = world.planner.words(for: offer, name: "Name", at: now)
    #expect(
      words.detail?.text.contains("1 hour later") != true,
      "\(words.title.text) \(words.detail?.text ?? "") \(words.accept.text)")
  }

  /// The early start's sentence, with an alarm they set later than that night's unlock.
  @Test func theAlarmSentenceMatchesTheirAlarm() async throws {
    let world = await typed()
    await world.tell(.wakes, "alarm", at: world.at(0, 14))
    _ = await world.planner.send(.setLine(.alarm, .init(7, 30), ends: nil), at: world.at(0, 14))
    let now = world.at(2, 18)
    world.planner.calendarTimes(lastEnd: nil, firstStart: world.at(3, 7, 30), at: now)
    let offer = try #require(world.planner.offer(at: now))
    let detail = world.planner.words(for: offer, name: "Name", at: now).detail?.text ?? ""
    #expect(!detail.contains("unlock when your alarm rings"), "\(detail)")
  }
}
