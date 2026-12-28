import Foundation
import Promises
import Testing

@testable import Trials

private let coffee = Change(.lateCoffee, at: .init(14, 50))

/// Lives day by day. The change really brings sleep `effect` minutes sooner, on top of a little
/// that differs from night to night.
private func live(
  _ life: inout Life, days: ClosedRange<Int>, effect: Int,
  during: (Int) -> Situation = { _ in [] }
) {
  for day in days {
    life.be(day)
    life.around.situation = during(day)
    let night = life.night(day - 1)
    if day > 1, let trial = life.trials.all.last {
      let on = trial.side(on: night, in: life.calendar) == .first
      let slept = SleepStart(
        night, TimeOfDay(23, 30).adding((day * 7) % 11 - 5 - (on ? effect : 0)))
      life.around.sleeps = Array(((life.around.sleeps ?? []) + [slept]).suffix(14))
    }
    life.trials.look(at: life.around)
  }
}

private func started() -> Life {
  var life = Life()
  life.send(.startUntilClear(coffee))
  return life
}

@Suite struct UntilClearTests {
  @Test func halfOfEveryBlockHasTheChange() throws {
    let trial = try #require(started().trials.all.last)
    #expect(trial.order.count == 90)
    for block in 0..<22 {
      #expect(trial.order[block * 4..<block * 4 + 4].count { $0 == .first } == 2)
    }
  }

  @Test func itEndsAtAClearAnswerAndThePlanMayChange() throws {
    var life = started()
    #expect(life.trials.toldToThePlan(life.around).first == "open")
    live(&life, days: 1...20, effect: 45)
    #expect(life.trials.latest(life.around) == .running)
    live(&life, days: 21...22, effect: 45)
    let trial = try #require(life.trials.all.last)
    #expect(trial.until?.verdict?.kind == .helped)
    #expect(trial.until?.verdict?.days == 20)
    #expect(trial.last(in: life.calendar) == life.night(20))
    #expect(life.trials.latest(life.around) == .ready)
    #expect(life.trials.toldToThePlan(life.around) == ["off"])
  }

  @Test func theAnswerStaysWhenNightsAreCorrectedAndGoesWhenTheyreDeleted() throws {
    var life = started()
    live(&life, days: 1...22, effect: 45)
    let verdict = try #require(life.trials.all.last?.until?.verdict)
    life.around.sleeps = life.around.sleeps?.map { SleepStart($0.night, .init(2, 0)) }
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.until?.verdict == verdict)
    life.trials.delete(life.night(15), in: life.calendar)
    let trial = try #require(life.trials.all.last)
    #expect(trial.until?.verdict == nil)
    #expect(trial.until?.withdrawn == true)
    #expect(life.trials.latest(life.around) == nil)
    live(&life, days: 23...40, effect: 45)
    #expect(life.trials.all.last?.until?.verdict == nil)
    #expect(life.trials.all.last?.sleeps.contains { $0.night == life.night(15) } == false)
  }

  @Test func aDeletedNightIsNeverReadAgain() {
    var life = started()
    live(&life, days: 1...10, effect: 0)
    life.trials.delete(life.night(9), in: life.calendar)
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.sleeps.count == 8)
  }

  @Test func aTripInTheMiddleIsNotCountedAndItCarriesOn() throws {
    var life = started()
    live(&life, days: 1...35, effect: 45) { (8...17).contains($0) ? .away : [] }
    let trial = try #require(life.trials.all.last)
    #expect(trial.ended == nil)
    #expect(trial.leftOut == (8...17).map { life.night($0) })
    #expect(trial.samples(in: life.calendar).allSatisfy { $0.day < 25 })
    // The twentieth day that counts is ten days later than it would have been.
    #expect(trial.until?.verdict?.days == 20)
    #expect(trial.last(in: life.calendar) == life.night(30))
  }

  @Test func withoutNightsItStopsAtDayNinetyWithNoClearAnswer() {
    var life = started()
    for day in 1...93 {
      life.be(day)
      life.trials.look(at: life.around)
    }
    #expect(life.trials.all.last?.until?.verdict?.kind == .noClearAnswer)
    #expect(life.trials.latest(life.around) == .tooFew)
  }

  @Test func itCanBeEndedAnyDay() {
    var life = started()
    live(&life, days: 1...12, effect: 45)
    life.send(.end)
    #expect(life.trials.all.last?.ended == .byThem)
    #expect(life.trials.all.last?.last(in: life.calendar) == life.night(12))
    #expect(life.trials.latest(life.around) == nil)
  }

  @Test func aTenDayTestFromAnOldFileKeepsItsOwnRules() throws {
    let days = #""first","second","first","second","first","second","first","second""#
    let old = """
      {"all":[{"pair":{"first":{"habit":"lateCoffee","time":{"minutes":890}}},
      "starts":{"year":2026,"month":12,"day":31},
      "order":[\(days),"first","second"],"leftOut":[],"sleeps":[]}]}
      """
    var life = Life()
    life.trials = try JSONDecoder().decode(Trials.self, from: Data(old.utf8))
    life.be(3)
    #expect(life.trials.all.last?.until == nil)
    #expect(life.trials.toldToThePlan(life.around).first == "on")
    life.around.situation = .away
    life.trials.look(at: life.around)
    #expect(life.trials.all.last?.ended == .somethingChanged)
  }
}
