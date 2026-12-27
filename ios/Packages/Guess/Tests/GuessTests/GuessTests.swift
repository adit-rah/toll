import Foundation
import Promises
import Testing

@testable import Guess

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  return calendar
}()

/// Friday 2 January 2026.
private let first = Night(year: 2026, month: 1, day: 2)

private func night(_ n: Int) -> Night { first.adding(n, in: calendar) }

/// A moment on night `n`, in minutes after its noon.
private func moment(_ n: Int, _ minutes: Int, _ zone: Calendar = calendar) -> Date {
  let night = night(n)
  let noon = DateComponents(year: night.year, month: night.month, day: night.day, hour: 12)
  return zone.date(from: noon)!.addingTimeInterval(Double(minutes) * 60)
}

private func day(
  _ n: Int, _ asleep: Int = 690, _ wake: Int = 1140, from: SleepDay.From = .sleep
) -> SleepDay {
  SleepDay(asleep: moment(n, asleep), wake: moment(n, wake), zone: "GMT", from: from)
}

struct GuessTests {
  private func guess(_ n: Int, _ days: [SleepDay]) -> Guess? {
    Guess(for: night(n), from: days, calendar: calendar)
  }

  @Test func theirOwnNightsCrowdOutThePretendOnes() throws {
    let days = (0..<20).map { day($0, 810, 1260) }
    let made = try #require(guess(20, days))
    #expect(made.asleep.middle == 810)
    #expect(made.wake.middle == 1260)
    // One night moves it only part of the way.
    let one = try #require(guess(1, Array(days.prefix(1))))
    #expect(one.asleep.middle < 810 && one.asleep.middle >= 690)
    #expect(guess(0, days) == nil)
  }

  @Test func oldDaysAndTheOtherKindOfDayCountLess() throws {
    let moved = (0..<90).map { day($0, $0 < 50 ? 600 : 780) }
    #expect(try #require(guess(90, moved)).asleep.middle == 780)
    // Nights 0 and 1 of each week are Friday and Saturday.
    let week = (0..<28).map { day($0, $0 % 7 < 2 ? 840 : 660) }
    // The pretend days still count for something after 4 weeks.
    let friday = try #require(guess(28, week)).asleep.middle
    #expect(friday > (try #require(guess(31, week))).asleep.middle + 60)
    #expect(try #require(guess(31, week)).asleep.middle == 660)
  }

  @Test func nothingFromTonightOnGetsIn() {
    let days = (0..<20).map { day($0, 660 + $0) }
    let later = days + [day(20, 900, 1300), day(25, 400, 900)]
    #expect(guess(20, days) == guess(20, later))
    #expect(
      Rival.middle(for: night(20), from: days, calendar: calendar)
        == Rival.middle(for: night(20), from: later, calendar: calendar))
  }

  @Test func theRangeComesFromPastMissesOnceThereAreTen() throws {
    let days = (0..<20).map { day($0) }
    let misses = (1...10).map { Clock(asleep: -$0 * 10, wake: $0) }
    let spread = try #require(guess(20, days))
    #expect(spread.asleep.high == spread.asleep.middle)
    let nine = Guess(for: night(20), from: days, calendar: calendar, past: Array(misses.prefix(9)))
    #expect(nine == spread)
    let ten = try #require(Guess(for: night(20), from: days, calendar: calendar, past: misses))
    // The 9th of 10: 8 in 10 of the next ones, counting the next itself.
    #expect(ten.asleep == Likely(low: 600, middle: 690, high: 780))
    #expect(ten.wake.high - ten.wake.middle == 9)
  }

  @Test func stepsOnlyWithUnderSevenNightsOfSleepAndNeverMixed() throws {
    let steps = (0..<20).map { day($0, 800, 1200, from: .steps) }
    let few = try #require(guess(20, steps + (14..<20).map { day($0, 600) }))
    #expect(few.from == .steps && few.asleep.middle == 800)
    let enough = try #require(guess(20, steps + (13..<20).map { day($0, 600) }))
    #expect(enough.from == .sleep && enough.asleep.middle < 700)
  }

  @Test func clockTimesAreTheNightsOwn() throws {
    // Half past 11 to 7 in Tokyo reads the same as at home.
    var tokyo = calendar
    tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let away = (0..<20).map {
      SleepDay(asleep: moment($0, 690, tokyo), wake: moment($0, 1140, tokyo), zone: "Asia/Tokyo")
    }
    let made = try #require(guess(20, away))
    #expect(made.asleep.middle == 690 && made.wake.middle == 1140)
  }
}

struct ScoreTests {
  private var days: [SleepDay] { (0..<10).map { day($0) } }

  @Test func aGuessIsWrittenBeforeItsNightAndNeverChanged() throws {
    var book = GuessBook()
    // 3 am belongs to the evening before, which is past guessing.
    book.guess(at: moment(9, 900), from: days, calendar: calendar)
    #expect(book.nights.isEmpty)
    // Nor is one made when the night's record is in.
    book.guess(at: moment(9, 300), from: days, calendar: calendar)
    #expect(book.nights.isEmpty)
    book.guess(at: moment(10, 300), from: days, calendar: calendar)
    let made = try #require(book[night(10)])
    book.guess(at: moment(10, 400), from: days + [day(8, 900, 1300)], calendar: calendar)
    #expect(book.nights == [made])

    let slept = days + [day(10, 720, 1150)]
    // Not until the night is over.
    book.score(at: moment(10, 1200), from: slept, calendar: calendar)
    #expect(book[night(10)] == made)
    book.score(at: moment(11, 60), from: slept, calendar: calendar)
    let scored = try #require(book[night(10)])
    #expect(scored.miss == Clock(asleep: 30, wake: 10))
    #expect(scored.guess == made.guess)
    book.score(at: moment(12, 60), from: days + [day(10, 500, 1000)], calendar: calendar)
    book.guess(at: moment(10, 300), from: days, calendar: calendar)
    #expect(book.nights == [scored])
  }

  @Test func aNightWithNoRecordIsLeftOutAndStepsDoNotStandInForSleep() {
    var book = GuessBook()
    book.guess(at: moment(10, 300), from: days, calendar: calendar)
    book.score(at: moment(12, 60), from: days + [day(10, from: .steps)], calendar: calendar)
    #expect(book.nights.count == 1 && Score(book).nights == 0)
  }

  @Test func itMayBeUsedOnlyWithThirtyNightsAndASmallerMiss() {
    func book(_ count: Int, rival: Int) -> GuessBook {
      let likely = Likely(low: 660, middle: 690, high: 720)
      let guess = Guess(asleep: likely, wake: likely, from: .sleep)
      return GuessBook(
        (0..<count).map {
          Scored(
            night: night($0), guess: guess, rival: Clock(asleep: rival, wake: rival),
            actual: Clock(asleep: 700, wake: 700))
        })
    }
    #expect(!Score(book(29, rival: 600)).mayBeUsed)
    #expect(Score(book(30, rival: 600)).mayBeUsed)
    #expect(!Score(book(30, rival: 690)).mayBeUsed)
    #expect(Score(book(40, rival: 600)).nights == 30)
  }

  @Test func ninetyNightsAreKept() {
    var book = GuessBook()
    var all = days
    for n in 10..<120 {
      book.guess(at: moment(n, 300), from: all, calendar: calendar)
      all.append(day(n))
    }
    #expect(book.nights.count == 90)
  }
}

/// Made-up people whose usual time wanders, who stay up later at weekends and have a wild night now
/// and then. Where the usual time creeps one way for weeks the rival does better, since old nights
/// still count for half after a month; the score is what catches that.
struct MadeUpPeopleTests {
  private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var x = state
      x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
      x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
      return x ^ (x >> 31)
    }
    mutating func normal() -> Double {
      let a = Double.random(in: 1e-9..<1, using: &self)
      let b = Double.random(in: 0..<1, using: &self)
      return (-2 * log(a)).squareRoot() * cos(2 * .pi * b)
    }
  }

  /// The same guesses as were written down evening by evening, so nothing later gets in.
  @Test func pastNightsAreReplayedAsTheyWouldHaveBeen() {
    var dice = Dice(state: 3)
    let days = (0..<50).map { n in
      let asleep = 690 + Int(40 * dice.normal())
      return day(n, asleep, asleep + 460)
    }
    var lived = GuessBook()
    for n in 0..<50 {
      lived.guess(at: moment(n, 360), from: Array(days.prefix(n)), calendar: calendar)
      lived.score(at: moment(n + 1, 0), from: Array(days.prefix(n + 1)), calendar: calendar)
    }
    let replayed = GuessBook.replayed(days, until: moment(50, 60), calendar: calendar)
    #expect(replayed == lived)
    #expect(Score(replayed).nights == 30)
    #expect(GuessBook.replayed([], until: moment(50, 60), calendar: calendar).nights.isEmpty)
  }

  @Test func theGuessIsNoWorseThanTheRivalAndTheRangeIsHonest() {
    var dice = Dice(state: 7)
    var misses: [Int] = []
    var rivals: [Int] = []
    var (inside, ends) = (0, 0)
    for _ in 0..<200 {
      var level = 700 + 50 * dice.normal()
      let noise = 20 + Double.random(in: 0..<30, using: &dice)
      let weekend = Double.random(in: 0..<90, using: &dice)
      let length = 450 + 40 * dice.normal()
      var days: [SleepDay] = []
      var book = GuessBook()
      for n in 0..<60 {
        book.guess(at: moment(n, 300), from: days, calendar: calendar)
        level += 8 * dice.normal()
        let wild = Double.random(in: 0..<1, using: &dice) < 0.08 ? 120.0 : 0
        let free = n % 7 < 2 ? weekend : 0
        let asleep = Int(level + free + wild + noise * dice.normal())
        let wake = asleep + Int(length + 30 * dice.normal())
        days.append(day(n, asleep, wake))
        book.score(at: moment(n + 1, 60), from: days, calendar: calendar)
        guard let entry = book[night(n)], let miss = entry.miss, let rival = entry.rivalMiss,
          let actual = entry.actual
        else { continue }
        misses.append((abs(miss.asleep) + abs(miss.wake)) / 2)
        rivals.append((abs(rival.asleep) + abs(rival.wake)) / 2)
        ends += 2
        inside += (entry.guess.asleep.holds(actual.asleep) ? 1 : 0)
        inside += (entry.guess.wake.holds(actual.wake) ? 1 : 0)
      }
    }
    let typical = misses.sorted()[misses.count / 2]
    let rival = rivals.sorted()[rivals.count / 2]
    let mean = Double(misses.reduce(0, +)) / Double(misses.count)
    let rivalMean = Double(rivals.reduce(0, +)) / Double(rivals.count)
    let share = 100 * inside / ends
    print("typical \(typical) vs \(rival), mean \(mean) vs \(rivalMean), in \(share)%")
    #expect(typical <= rival)
    #expect((70...90).contains(share))
  }
}
