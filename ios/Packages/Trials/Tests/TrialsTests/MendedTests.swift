import Foundation
import Promises
import Testing

@testable import Trials

private func uneven(_ life: Life, _ day: Int) -> SleepStart {
  life.sleep(day, TimeOfDay(23, 0).adding((day * 137) % 301 - 150))
}

private func morning(
  _ life: inout Life, _ day: Int, at: TimeOfDay = .init(10, 0),
  worn: (Int) -> Bool = { _ in true }, paused: Bool = false
) {
  life.be(day, at)
  life.around.paused = paused
  life.around.sleeps = (max(1, day - 14)..<max(1, day)).filter(worn).map { uneven(life, $0) }
  life.trials.look(at: life.around)
}

private func started() -> Life {
  var life = Life()
  life.send(.startUntilClear(Change(.lateCoffee, at: .init(14, 50))))
  return life
}

@Suite struct MendedTests {
  @Test(arguments: [false, true])
  func aDeletedNightLeavesATenDayTestToo(finished: Bool) throws {
    var life = Life()
    life.start()
    life.live(to: finished ? 12 : 5)
    if finished { life.send(.keep([.lateCoffee])) }
    let night = try #require(life.trials.all.last?.sleeps.first?.night)
    life.trials.delete(night, in: life.calendar)
    #expect(life.trials.all.last?.sleeps.contains { $0.night == night } == false)
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.sleeps.contains { $0.night == night } == false)
    life.trials.delete(nil, in: life.calendar)
    life.trials.look(at: life.around)
    let trial = try #require(life.trials.all.last)
    #expect(trial.sleeps.isEmpty)
    #expect(Results(trial, in: life.calendar) == nil)
  }

  @Test func aBreakIsNotThreeWeeksWithoutNights() {
    var life = started()
    for day in 1...5 { morning(&life, day) }
    for day in 6...45 { morning(&life, day, at: .init(13, 0), paused: true) }
    for day in 46...50 { morning(&life, day, at: .init(13, 0)) }
    #expect(life.trials.all.last?.until?.verdict == nil)
  }

  @Test func nothingIsAnsweredWhileOneKindOfDayIsMissingFarMore() {
    let changed = (0..<40).map { $0 % 4 < 2 }
    // Sooner with the change on every night known, but most nights with it are lost.
    let samples = (0..<40).compactMap { day -> ClearRule.Sample? in
      let on = changed[day]
      if on, day % 8 > 1 || day % 16 == 0 { return nil }
      return .init(
        day: day, on: on, weekend: day % 7 >= 5, asleep: Double((on ? 620 : 700) + day % 3))
    }
    #expect(samples.count { $0.on } >= 6)
    #expect(ClearRule.look(samples, days: 40, on: 20) == nil)
  }

  @Test func aLookWaitsForLastNightOrNoon() {
    var life = started()
    for day in 1...10 { morning(&life, day) }
    // Back on day 25, with what was read before.
    life.be(25)
    life.around.sleeps = (1..<10).map { uneven(life, $0) }
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.until?.looked == 0)
    morning(&life, 25)
    #expect(life.trials.all.last?.until?.looked == 20)
  }

  @Test func noonIsEnoughWithoutLastNight() {
    var life = started()
    for day in 1...20 { morning(&life, day) }
    morning(&life, 21) { $0 < 20 }
    #expect(life.trials.all.last?.until?.looked == 0)
    morning(&life, 21, at: .init(12, 1)) { $0 < 20 }
    #expect(life.trials.all.last?.until?.looked == 20)
  }

  @Test(arguments: [200, 60])
  func aClockSetBackUndoesAnEndFromOneSetAhead(ahead: Int) {
    var life = started()
    for day in 1...30 { morning(&life, day) }
    for day in [ahead, ahead + 1] {
      life.be(day, .init(13, 0))
      life.around.sleeps = (1..<30).map { uneven(life, $0) }
      life.trials.look(at: life.around)
    }
    #expect(life.trials.all.last?.until?.verdict != nil)
    for day in 31...50 { morning(&life, day) }
    #expect(life.trials.all.last?.until?.verdict == nil)
    #expect(life.trials.all.last?.until?.looked == 40)
    #expect(life.trials.running(life.around) != nil)
  }
}
