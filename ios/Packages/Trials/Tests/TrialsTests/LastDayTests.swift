import Foundation
import Promises
import Testing

@testable import Trials

/// Too unlike each other for any answer.
private func uneven(_ life: Life, _ day: Int) -> SleepStart {
  life.sleep(day, TimeOfDay(23, 0).adding((day * 137) % 301 - 150))
}

/// A morning with the nights a tracker would still tell: the last 14 of those they wore it.
private func morning(
  _ life: inout Life, _ day: Int, worn: (Int) -> Bool = { _ in true }, paused: Bool = false
) {
  // After noon, when a look no longer waits for last night.
  life.be(day, .init(13, 0))
  life.around.paused = paused
  life.around.sleeps = (max(1, day - 14)..<max(1, day)).filter(worn).map { uneven(life, $0) }
  life.trials.look(at: life.around)
}

private func started() -> Life {
  var life = Life()
  life.send(.startUntilClear(Change(.lateCoffee, at: .init(14, 50))))
  return life
}

@Suite struct LastDayTests {
  @Test func itEndsOnThe130thDayWhateverIsMissing() throws {
    var life = started()
    // Paused 15 days of every 20, so 90 days that count would take over a year.
    for day in 1...130 { morning(&life, day, paused: (day - 1) % 20 >= 5) }
    #expect(life.trials.all.last?.until?.verdict == nil)
    morning(&life, 131, paused: true)
    let trial = try #require(life.trials.all.last)
    #expect(trial.until?.verdict?.kind == .noClearAnswer)
    #expect(trial.last(in: life.calendar) == life.night(130))
    #expect(life.trials.running(life.around) == nil)
  }

  @Test func thePlanIsNeverToldDaysPastTheLast() {
    var life = started()
    for day in 1...100 { morning(&life, day, paused: (day - 1) % 20 >= 5) }
    let trial = life.trials.all.last
    #expect(trial.map { $0.last(in: life.calendar) <= life.night(130) } == true)
  }

  @Test func threeWeeksWithNoNightEndsIt() throws {
    var life = started()
    for day in 1...33 { morning(&life, day) { $0 <= 10 } }
    #expect(life.trials.all.last?.until?.verdict == nil)
    for day in 34...35 { morning(&life, day) { $0 <= 10 } }
    let trial = try #require(life.trials.all.last)
    #expect(trial.until?.verdict?.kind == .noClearAnswer)
    #expect(trial.last(in: life.calendar) == life.night(31))
  }

  @Test func aHoleThatOnlyShowsLaterEndsItToo() throws {
    var life = started()
    for day in 1...10 { morning(&life, day) }
    // Closed for 40 days: the tracker tells the last 14, and the 26 before are lost.
    morning(&life, 50)
    #expect(life.trials.all.last?.until?.verdict?.kind == .noClearAnswer)
  }

  @Test func oldNightsAtTheFirstOpeningEndNothing() {
    var life = started()
    for day in 1...10 { morning(&life, day) }
    // Back after 25 days, before the tracker has been read again.
    life.be(35)
    life.around.sleeps = (1..<10).map { uneven(life, $0) }
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.until?.verdict == nil)
    morning(&life, 35)
    morning(&life, 36)
    #expect(life.trials.all.last?.until?.verdict == nil)
    #expect(life.trials.all.last?.until?.over == nil)
  }

  @Test func deletingEveryNightDoesNotEndIt() {
    var life = started()
    for day in 1...30 { morning(&life, day) }
    life.trials.delete(nil, in: life.calendar)
    for day in 31...33 { morning(&life, day) { $0 > 30 } }
    #expect(life.trials.all.last?.until?.verdict == nil)
    #expect(life.trials.all.last?.sleeps.count == 2)
  }

  @Test func nightsThatAreMostlyTheSameDontHideADifference() throws {
    // 23:00 on every night with the change, and on the others too but for some that are 90 later.
    let samples = (0..<40).map { day in
      let on = day % 4 < 2
      let late = !on && day % 5 < 2
      return ClearRule.Sample(
        day: day, on: on, weekend: day % 7 >= 5, asleep: late ? 750 : 660)
    }
    let found = try #require(ClearRule.difference(samples, days: 40))
    #expect(found.minutes > 20)
    #expect(ClearRule.look(samples, days: 40, on: 20)?.kind != .noBigDifference)
  }
}
