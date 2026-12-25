import Foundation
import Promises
import Testing

@testable import PlanEngine

private let answerNames: [String: KeepsUp] = [
  "track": .losesTrack, "only": .onlyFreeTime, "thinking": .cantStopThinking,
  "late": .notSleepyYet, "trouble": .troubleSleeping, "changes": .scheduleChanges,
]

struct WorkedExamples {
  @Test func thereAreAll44() {
    #expect(Case.all.map(\.number) == Array(1...44))
  }

  @Test(arguments: Case.all)
  func matches(_ example: Case) async throws {
    let got: String
    switch example.kind {
    case "plan": got = try await plan(example)
    case "usual": got = usual(example)
    case "tonight": got = tonight(example)
    case "clocks": got = await clocks(example)
    case "skipped": got = try skipped(example)
    case "zones": got = try zones(example)
    case "reminders": got = reminders(example)
    case "ignored": got = ignored(example)
    case "order": got = order(example)
    case "setup": got = setup(example)
    default: got = await weeks(example)
    }
    if example.fault {
      #expect(got != example.out, "gives the old result again")
    } else if example.kind == "ignored" {
      // The rest of the line is what the old rule did.
      #expect(example.out.hasPrefix(got + "."))
    } else {
      #expect(got == example.out)
    }
  }

  /// Through the real plan: their nights in, their answers told, the lock set, the lines read back.
  private func plan(_ example: Case) async throws -> String {
    let p = try #require(example.in.person)
    let world = World()
    let now = world.at(0, 13)
    let nights = (-28..<0).map { day in
      let weekend = world.isWeekend(day)
      return world.sleep(
        day, .init(minutes: weekend ? p.weekendAsleep ?? p.asleep : p.asleep),
        .init(minutes: weekend ? p.weekendWake ?? p.wake : p.wake))
    }
    world.planner.read(nights: nights, at: now)
    _ = await world.planner.send(
      .told(
        question: PlanQuestion.keepsUp.rawValue,
        answers: p.answers.compactMap { answerNames[$0]?.rawValue }), at: now)
    let coffee: Coffee =
      p.coffee == "after lunch" ? .moreAfterLunch : p.coffee == "no" ? .no : .morning
    await world.tell(.coffee, coffee.rawValue, at: now)
    await world.tell(.outside, p.outside ? "yes" : "no", at: now)
    if p.easy { await world.tell(.easyStart, "yes", at: now) }
    if p.day {
      await world.tell(.sleepsInDay, "yes", at: now)
    } else {
      await world.tell(.start, "yes", at: now)
    }
    if let shift = example.in.shift, shift > 0 {
      world.lock.change(try #require(world.lock.usual()).shifted(by: -shift))
    }
    for (kind, minutes) in p.own {
      let line: PlanLineKind = kind == "lock" ? .lock : .tomorrowsTasks
      _ = await world.planner.send(.setLine(line, .init(minutes: minutes), ends: nil), at: now)
    }
    let plan = try #require(world.planner.plan(at: now))
    let lines = example.in.weekend == true ? try #require(plan.weekend) : plan.lines
    let time = { (line: PlanLine) in line.time.map { PlanWords.time($0) } ?? "" }
    // One case asks for the lock alone.
    if example.out.count < 10 { return lines.first { $0.kind == .lock }.map(time) ?? "" }
    return lines.map { line in
      switch line.kind {
      case .unlock: "wake \(time(line))"
      case .goOutside:
        if line.time == nil {
          "outside once light"
        } else {
          "\(world.planner.opensCurtains() ? "curtains" : "outside") \(time(line))"
        }
      case .lastCoffee: "coffee \(time(line))"
      case .freeTime: "free \(time(line)) to \(line.ends.map { PlanWords.time($0) } ?? "")"
      case .dimLights: "dim \(time(line))"
      case .tomorrowsTasks: "tasks \(time(line))"
      case .reminder: "reminder \(time(line))"
      case .lock: "lock \(time(line))"
      case .alarm: "alarm \(time(line))"
      }
    }.joined(separator: ", ")
  }

  private func usual(_ example: Case) -> String {
    guard case .groups(let groups) = example.in.nights else { return "" }
    var day = 0
    var nights: [CleanNight] = []
    for group in groups {
      for _ in 0..<group.count {
        day += 1
        let asleep = TimeOfDay(minutes: group.asleep)
        let wake = TimeOfDay(minutes: group.wake)
        nights.append(
          CleanNight(
            night: .init(year: 2027, month: 1, day: day), asleep: asleep, wake: wake,
            minutes: asleep.forward(to: wake), zone: "GMT", offset: 0, from: .sleep,
            weekend: group.weekend,
            day: .init(asleep: .distantPast, wake: .distantPast, zone: "GMT")))
      }
    }
    let usual = Usual.of(nights)
    switch usual.missing {
    case .tooFewNights: return "fewer than 7 nights"
    case .tooSpread: return "times too spread out to have a usual"
    case nil: break
    }
    if example.out == "one set" { return usual.weekend == nil ? "one set" : "split" }
    return usual.week.map { PlanWords.time($0.asleep) } ?? ""
  }

  private func tonight(_ example: Case) -> String {
    let lock = TimeOfDay(minutes: example.in.lock ?? 0)
    let wake = TimeOfDay(minutes: example.in.wake ?? 0)
    let world = World(lock: FakeLock(UsualHours(every: .init(lock: lock, unlock: wake))))
    let now = world.at(2, 18)
    let end = example.in.lastEnd.flatMap {
      world.night(2).date(at: .init(minutes: $0), in: world.calendar)
    }
    let start = example.in.first.map { world.at(3, $0 / 60, $0 % 60) }
    world.planner.calendarTimes(lastEnd: end, firstStart: start, at: now)
    let time = { (date: Date) in PlanWords.time(.init(of: date, in: world.calendar)) }
    return switch world.planner.offer(at: now)?.change {
    case .lateEvent(let at): "lock at \(time(at)) (late)"
    case .earlyStart(let span): "lock at \(time(span.lock)) (early)"
    default: "nothing"
    }
  }

  private func clocks(_ example: Case) async -> String {
    let lock = TimeOfDay(minutes: example.in.lock ?? 0)
    let world = World(lock: FakeLock(UsualHours(every: .init(lock: lock, unlock: .init(7)))))
    // Toronto's clocks go forward on March 14, 2027 and back on November 1, 2026.
    let monday =
      example.in.forward == true
      ? Night(year: 2027, month: 3, day: 8) : Night(year: 2026, month: 10, day: 26)
    func evening(_ days: Int) -> Date {
      Clock.date(day: monday.adding(days, in: world.calendar), at: .init(18), in: world.calendar)
        ?? .distantPast
    }
    guard let offer = world.planner.offer(at: evening(0)) else { return "nothing moves" }
    _ = await world.planner.send(.answer(offer.id, yes: true), at: evening(0))
    var out: [String] = []
    for (days, name) in ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].enumerated() {
      let before = world.lock.sent.count
      await world.planner.settle(at: evening(days))
      if world.lock.sent.count > before, case .tonight(let span) = world.lock.sent.last {
        out.append("\(name) \(PlanWords.time(.init(of: span.lock, in: world.calendar)))")
      }
    }
    return out.joined(separator: ", ")
  }

  /// The plan's own times. The lock's come from the shared rule.
  private func skipped(_ example: Case) throws -> String {
    let date = try #require(example.in.date)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: example.in.zone ?? ""))
    // The night before the clocks change holds that morning.
    let night = Night(year: date[0], month: date[1], day: date[2]).adding(-1, in: calendar)
    let time = TimeOfDay(minutes: try #require(example.in.lock))
    let moment = try #require(Clock.date(night: night, at: time, in: calendar))
    let real = TimeOfDay(of: moment, in: calendar)
    return String(format: "%02d:%02d", real.hour, real.minute)
  }

  private func zones(_ example: Case) throws -> String {
    let zone = try #require(example.in.zone)
    let days = try #require(example.in.instants).map {
      let asleep = Date(timeIntervalSince1970: Double($0))
      return SleepDay(asleep: asleep, wake: asleep.addingTimeInterval(7 * 3600), zone: zone)
    }
    let now = try #require(days.last).wake.addingTimeInterval(3600)
    let usual = Usual.of(Days.oneClock(Days.clean(days, before: now)))
    return PlanWords.time(try #require(usual.week).asleep)
  }

  private func reminders(_ example: Case) -> String {
    guard case .reminders(let wanted) = example.in.wanted else { return "" }
    return wanted.filter { Reminders.Wanted(rawValue: $0.name).map(Reminders.notifies) == true }
      .sorted { $0.at < $1.at }
      .map { "\($0.name) \(PlanWords.time(.init(minutes: $0.at)))" }
      .joined(separator: ", ")
  }

  private func ignored(_ example: Case) -> String {
    guard case .count(let nights) = example.in.nights else { return "" }
    // Never tapped: one is only ignored if it could be.
    var sent = 0
    var missed = 0
    var quiet = 0
    for _ in 0..<nights {
      if quiet > 0 {
        quiet -= 1
        continue
      }
      sent += 1
      if Reminders.canBeIgnored(.lock) { missed += 1 }
      if missed == 3 { (missed, quiet) = (0, 7) }
    }
    return "\(sent) reminders"
  }

  private func order(_ example: Case) -> String {
    guard case .changes(let names) = example.in.wanted else { return "" }
    let known: [String: PlanChange] = [
      "earlier": .earlier(lock: .init(22)),
      "weekday pattern": .oneWeekday(weekday: 5, lock: .init(23)),
      "clock change": .clocksChange(lock: .distantPast),
    ]
    let first = Offers.first(of: names.compactMap { known[$0] })
    return known.first { $0.value == first }?.key ?? ""
  }

  private func setup(_ example: Case) -> String {
    let keeps = Set((example.in.answers ?? []).compactMap { answerNames[$0] })
    let lies = example.in.liesAwake
    let first =
      switch AnswerRules.first(keeps, lieAwake: lies, sleepMinutes: example.in.sleep) {
      case .steadyMornings: "steady mornings"
      case .earlierNights: "earlier nights"
      case .nothingYet: "nothing yet"
      }
    let names: [RuledOut: String] = [
      .earlierNights: "earlier nights", .sleepTimes: "sleep times", .naps: "nap", .tests: "tests",
      .steadyMornings: "steady mornings", .weekendOffer: "weekend offer",
    ]
    let off = AnswerRules.ruledOut(keeps, lieAwake: lies).compactMap { names[$0] }.sorted()
    return "('\(first)', [\(off.map { "'\($0)'" }.joined(separator: ", "))])"
  }

  /// Week after week through the real plan, on nights that follow the lock as far as the case says.
  private func weeks(_ example: Case) async -> String {
    let input = example.in
    let asleep = TimeOfDay(minutes: input.asleep ?? 0)
    let wake = TimeOfDay(minutes: input.wake ?? 0)
    let measured = input.data ?? true
    let world = World()
    var nights: [SleepDay] = []
    if measured {
      nights = (-28..<0).map { world.sleep($0, asleep, wake) }
      world.planner.read(nights: nights, at: world.at(0, 12))
    }
    let start = world.at(0, 13)
    _ = await world.planner.send(
      .told(
        question: PlanQuestion.keepsUp.rawValue,
        answers: (input.answers ?? []).compactMap { answerNames[$0]?.rawValue }), at: start)
    if measured {
      await world.tell(.start, "yes", at: start)
    } else {
      _ = await world.planner.send(
        .usualTimes(asleep: asleep, awake: wake, weekend: false), at: start)
    }
    guard let setupLock = world.lockTime else { return "no lock" }
    var said: [String] = []
    var done = false
    for week in 0..<(input.weeks ?? 0) {
      let moved = world.lockTime.map { $0.minutes(to: setupLock) } ?? 0
      for day in (week * 7)..<(week * 7 + 7) {
        world.record(day, held: day - week * 7 < input.stayed ?? 7)
        let onset = asleep.adding(-Int(Double(moved) * (input.follows ?? 0)))
        if measured { nights.append(world.sleep(day, onset, wake)) }
      }
      let now = world.at((week + 1) * 7, 10)
      world.planner.read(nights: nights, at: now)
      if world.planner.questions(at: now).contains(.sooner) {
        await world.tell(.sooner, "same", at: now)
      }
      var entry: String?
      if let offer = world.planner.offer(at: now) {
        let name =
          switch offer.change {
          case .earlier: "earlier"
          case .goBack: "go back"
          case .lockLater: "lock later"
          default: "other"
          }
        let yes = input.yes ?? true
        _ = await world.planner.send(.answer(offer.id, yes: yes), at: now)
        entry = "\(week + 1): \(name)\(yes ? "" : " (no)")"
      }
      if !done, world.planner.questions(at: now).contains(.keptEightWeeks) {
        done = true
        entry = "\(week + 1): plan is working"
      }
      if let entry { said.append(entry) }
    }
    let list = said.isEmpty ? "no offers" : said.joined(separator: ", ")
    return "\(list). Lock \(world.lockTime.map { PlanWords.time($0) } ?? "")"
  }
}
