import Foundation
import Promises
import StandIns
import Testing

@testable import Trials

@Suite struct ResultsTests {
  @Test func theMiddleNightAcrossMidnight() {
    let odd: [TimeOfDay] = [.init(0, 30), .init(23, 10), .init(23, 50)]
    #expect(Results.middle(odd) == .init(23, 50))
    let even: [TimeOfDay] = [.init(0, 30), .init(23, 10), .init(23, 50), .init(0, 10)]
    #expect(Results.middle(even) == .init(0, 0))
    #expect(Results.middle([]) == nil)
  }

  @Test func eachNightGoesToItsOwnSide() throws {
    var life = Life()
    life.start()
    life.live(to: 11)
    let results = try #require(Results(life.trials.all[0], in: life.calendar))
    #expect(results.nights == 10)
    #expect(results.first.nights.count == 5)
    #expect(results.first.change == Life.pair.first)
    #expect(results.second.change == Life.pair.second)
    let trial = life.trials.all[0]
    #expect(
      results.first.nights.allSatisfy { trial.side(on: $0.night, in: life.calendar) == .first })
  }

  @Test func fourOfEachIsEnoughAndThreeIsNot() {
    var life = Life()
    life.start()
    let order = life.trials.all[0].order
    let first = order.indices.filter { order[$0] == .first }.map { $0 + 1 }
    let second = order.indices.filter { order[$0] == .second }.map { $0 + 1 }
    var enough = life
    enough.live(to: 12, missing: [first[0], second[0]])
    #expect(enough.trials.latest(enough.around) == .ready)
    life.live(to: 11, missing: [first[0], first[1]])
    // Last night may still be on its way.
    #expect(life.trials.latest(life.around) == .running)
    life.live(to: 12, missing: [first[0], first[1]])
    #expect(life.trials.latest(life.around) == .tooFew)
    #expect(Results(life.trials.all[0], in: life.calendar) == nil)
  }

  @Test func whatTheyKeepBecomesTheirRules() {
    var life = Life()
    life.start()
    life.send(.keep([.lateCoffee]))
    #expect(life.trials.rules.isEmpty)
    life.live(to: 11)
    life.send(.keep([.lateCoffee, .alcohol]))
    #expect(life.trials.rules == [Life.pair.first])
    #expect(life.trials.finished.map(\.kept) == [true, false])
    #expect(life.trials.tried == [.lateCoffee, .brightLights])
    #expect(life.trials.latest(life.around) == nil)
  }

  @Test func neitherKeepsNothing() {
    var life = Life()
    life.start()
    life.live(to: 11)
    life.send(.keep([]))
    #expect(life.trials.rules.isEmpty)
    #expect(life.trials.finished.count == 2)
  }

  @Test func aLaterNoReplacesAnEarlierYes() {
    var life = Life()
    life.start()
    life.live(to: 11)
    life.send(.keep([.lateCoffee]))
    #expect(life.trials.rules == [Life.pair.first])
    life.start()
    life.live(to: 22)
    #expect(life.trials.rules == [Life.pair.first])
    life.send(.keep([]))
    #expect(life.trials.rules.isEmpty)
    #expect(life.trials.finished.map(\.kept) == [false, false, true, false])
  }

  @Test func thePlanHidesTheLineThatIsNotTodays() {
    var life = Life()
    life.start()
    #expect(life.trials.hiddenToday(life.around).isEmpty)
    for day in 1...10 {
      life.live(to: day)
      let today = life.trials.today(life.around)?.habit
      let hidden = life.trials.hiddenToday(life.around)
      #expect(hidden.count == 1)
      #expect(today.map { !hidden.contains($0) } == true)
    }
    life.live(to: 11)
    #expect(life.trials.hiddenToday(life.around).isEmpty)
  }

  /// Told the evening before and never again, it still says what each day hides, and the test's own
  /// time for the other line.
  @Test func thePlanIsToldEveryDayAtOnce() {
    var life = Life()
    #expect(life.trials.toldToThePlan(life.around) == ["off"])
    life.start()
    let told = life.trials.toldToThePlan(life.around)
    #expect(told.count == 21 && told[0] == "on")
    for day in 1...10 {
      life.live(to: day)
      let night = life.night(day)
      let lines = life.trials.hiddenToday(life.around).compactMap(\.line)
      #expect(lines.count == 1)
      for line in lines {
        #expect(told.contains("\(line.rawValue) \(night.year)-\(night.month)-\(night.day)"))
      }
      if let change = life.trials.today(life.around), let line = change.habit.line,
        let time = change.time
      {
        let one = "\(line.rawValue) \(night.year)-\(night.month)-\(night.day) \(time.minutes)"
        #expect(told.contains(one))
      } else {
        Issue.record("Day \(day) has no time")
      }
    }
    life.live(to: 11)
    #expect(life.trials.toldToThePlan(life.around) == ["off"])
  }

  @Test func aDayLeftOutHidesBothLines() {
    var life = Life()
    life.start()
    life.live(to: 3)
    life.send(.leaveTodayOut)
    let night = life.night(3)
    let told = life.trials.toldToThePlan(life.around)
    #expect(told.count { $0.hasSuffix(" \(night.year)-\(night.month)-\(night.day)") } == 2)
  }
}
