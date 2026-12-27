import Foundation
import Promises
import Testing

@testable import Helps

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  return calendar
}()
private let first = Night(year: 2026, month: 1, day: 5)

private func normal(_ dice: inout Dice) -> Double {
  let a = Double.random(in: 1e-12..<1, using: &dice)
  let b = Double.random(in: 0..<1, using: &dice)
  return (-2 * log(a)).squareRoot() * cos(2 * .pi * b)
}

/// Made-up nights whose neighbours are alike, weekends later, with habits that run in streaks.
/// `effect` is how much sooner and longer they sleep when the lock is kept.
private func nights(_ count: Int, effect: Double, seed: UInt64) -> [HelpNight] {
  var dice = Dice(seed: seed)
  var onset = 0.0
  var length = 0.0
  var early = false
  var late = false
  return (0..<count).map { n in
    let night = first.adding(n, in: calendar)
    let weekend = HelpNight.isWeekend(night)
    onset = 0.3 * onset + 43 * normal(&dice)
    length = 0.3 * length + 43 * normal(&dice)
    if Double.random(in: 0..<1, using: &dice) > 0.65 { early = Bool.random(using: &dice) }
    if Double.random(in: 0..<1, using: &dice) > 0.65 { late = Bool.random(using: &dice) }
    let gain = early ? 0 : effect
    return HelpNight(
      night: night, weekend: weekend, asleepAt: 690 + (weekend ? 60 : 0) + Int(onset - gain),
      minutesAsleep: 420 + (weekend ? 40 : 0) + Int(length + gain), unlockedEarly: early,
      lockedAt: late ? 720 : 630, afterEarlierLock: n >= count / 2)
  }
}

private func ranked(_ nights: [HelpNight], situation: Situation = []) -> [Thing] {
  var dice = Dice(seed: 7)
  return Ranking.worthTesting(nights, situation: situation, using: &dice)
}

struct RankingTests {
  @Test func aRealDifferenceComesFirstForMostPeople() {
    let top = (0..<100).count {
      ranked(nights(60, effect: 45, seed: UInt64(5000 + $0))).first == .lockKept
    }
    print("45 minutes, 60 nights: ranked first for \(top) of 100")
    #expect(top > 50)
  }

  @Test func nothingIsRankedWhileItsQuiet() {
    let all = nights(60, effect: 45, seed: 1)
    #expect(!ranked(all).isEmpty)
    for situation in [Situation.healthCaution, .newBaby, .shifts, .justTheLock, .troubleSleeping] {
      #expect(ranked(all, situation: situation).isEmpty)
    }
  }
}

struct TestAnswerTests {
  private func answer(_ first: [Int], _ second: [Int]) -> TestAnswer? {
    var dice = Dice(seed: 3)
    return TestAnswer.of(first: first, second: second, using: &dice)
  }

  @Test func aPlainDifferenceHelpsAndAnUnclearOneSaysNothing() {
    let early = [600, 605, 610, 615, 620]
    let late = [700, 705, 710, 715, 720]
    guard case .helped(.first, 100, let low, let high) = answer(early, late) else {
      Issue.record("not helped")
      return
    }
    #expect(low >= 1 && low <= 100 && high >= 100)
    #expect(answer([600, 700, 650, 720, 610], [610, 690, 660, 700, 640]) == nil)
    let same = Array(repeating: 690, count: 10)
    #expect(answer(same, same) == .madeNoDifference(low: 0, high: 0))
  }

  /// 1,000 made-up people whose change does nothing.
  @Test func chanceAloneRarelySaysHelped() {
    let none = Sureness.of(days: 10, effect: 0, people: 1000, seed: 11)
    print("no effect, 10 days: \(none.helped) of 1000 told it helped")
    #expect(none.helped <= 20)
  }

  @Test func howSureEachLengthIs() {
    for days in [10, 14, 20, 28] {
      let cells = [0.0, 15, 30, 45].map {
        Sureness.of(days: days, effect: $0, people: 250, seed: UInt64(days * 100) + UInt64($0))
      }
      print(
        "\(days) days, effect 0/15/30/45: helped \(cells.map(\.helped)), "
          + "no difference \(cells.map(\.noDifference)) of 250")
    }
  }
}

private func date(_ night: Night) -> Date {
  calendar.date(
    from: DateComponents(year: night.year, month: night.month, day: night.day, hour: 20))!
}

struct InputTests {
  @Test func theNewestEarlierLockEndsWhenTheyGoBack() {
    func said(_ n: Int, _ change: PlanChange) -> PlanEvent {
      PlanEvent(at: date(first.adding(n, in: calendar)), what: .changed(change))
    }
    let lock = TimeOfDay(22, 0)
    let earlier = EarlierLock(
      [
        said(20, .goBack(lock: lock)), said(5, .earlier(lock: lock)),
        said(10, .earlier(lock: lock)),
      ],
      calendar: calendar)
    #expect(earlier?.from == first.adding(10, in: calendar))
    #expect(earlier?.until == first.adding(20, in: calendar))
    #expect(EarlierLock([], calendar: calendar) == nil)
  }

  @Test func nothingElseCanBeGivenToTheRules() {
    let one = nights(1, effect: 0, seed: 1)[0]
    #expect(
      Mirror(reflecting: one).children.compactMap(\.label) == [
        "night", "weekend", "asleepAt", "minutesAsleep", "unlockedEarly", "lockedAt",
        "afterEarlierLock",
      ])
    #expect(
      Mirror(reflecting: one).children.map { "\(type(of: $0.value))" } == [
        "Night", "Bool", "Int", "Int", "Optional<Bool>", "Optional<Int>", "Optional<Bool>",
      ])
    #expect(Thing.allCases == [.lockKept, .earlierLock, .usualTime])
  }

  private func day(_ n: Int, zone: String = "GMT", from: SleepDay.From = .sleep) -> SleepDay {
    let asleep = date(first.adding(n, in: calendar)).addingTimeInterval(3 * 3600)
    return SleepDay(
      asleep: asleep, wake: asleep.addingTimeInterval(8 * 3600), zone: zone, from: from)
  }

  private func made(_ days: [SleepDay], aside: Set<Night> = [], records: [NightRecord] = [])
    -> [HelpNight]
  {
    HelpNight.all(
      days, records: records, earlier: nil, setAside: aside, calendar: calendar)
  }

  @Test func nightsLeftOutChangeNothing() {
    let days = (0..<30).map { day($0) }
    let plain = made(days)
    #expect(plain.count == 30)
    #expect(made(days + [day(40, from: .steps)]) == plain)
    #expect(made(days + [day(40)], aside: [first.adding(40, in: calendar)]) == plain)
    #expect(made(days + [day(40, zone: "Asia/Tokyo")]) == plain)
    let paused = NightRecord(
      night: first.adding(40, in: calendar), planned: nil, start: .onTime, end: .notDue, version: 1,
      whyNotDue: .paused)
    #expect(made(days + [day(40)], records: [paused]) == plain)
  }
}
