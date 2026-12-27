import Foundation
import Promises
import StandIns

@testable import Trials

/// One made-up person whose days a test can walk through.
struct Life {
  var around: Around
  var trials = Trials()
  var dice = Dice(seed: 7)
  static let start = Night(year: 2026, month: 12, day: 30)

  init(
    zone: String = "America/New_York", lock: TimeOfDay = .init(23, 10),
    unlock: TimeOfDay = .init(7, 0)
  ) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    around = Around(
      now: .distantPast, calendar: calendar,
      usual: UsualHours(every: .init(lock: lock, unlock: unlock)), health: .clear,
      sleeps: [])
    be(0)
    around.sleeps = (1...14).map { sleep(-$0) }.reversed()
  }

  var calendar: Calendar { around.calendar }

  func night(_ day: Int, from: Night = Life.start) -> Night { from.adding(day, in: calendar) }

  func sleep(_ day: Int, _ time: TimeOfDay = .init(23, 40)) -> SleepStart {
    SleepStart(night(day), time)
  }

  /// Day 0 is when they start; the first day of the test is day 1.
  mutating func be(_ day: Int, _ time: TimeOfDay = .init(10, 0)) {
    let night = night(day)
    var parts = DateComponents(year: night.year, month: night.month, day: night.day)
    parts.hour = time.hour
    parts.minute = time.minute
    around.now = calendar.date(from: parts)!
  }

  mutating func send(_ command: TrialCommand) {
    trials.carryOut(command, around, using: &dice)
  }

  static let pair = Pair(
    Change(.lateCoffee, at: .init(14, 50)), Change(.brightLights, at: .init(22, 0)))

  mutating func start(_ pair: Pair = Life.pair) { send(.start(pair)) }

  /// Lives to that morning, with a night known for each one passed but these.
  mutating func live(to day: Int, missing: Set<Int> = [], time: TimeOfDay = .init(23, 40)) {
    for day in 1...day {
      be(day)
      if day > 1, !missing.contains(day - 1) {
        let slept = sleep(day - 1, time)
        around.sleeps = (around.sleeps ?? []).filter { $0.night != slept.night } + [slept]
      }
      around.sleeps = around.sleeps.map { Array($0.suffix(14)) }
      trials.look(at: around)
    }
  }
}
