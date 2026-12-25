import Foundation
import Promises
import StandIns
import Testing

@testable import Trials

@Suite struct TrialTests {
  @Test func fiveDaysOfEachInAnOrderThatDiffers() {
    var orders: Set<[Trial.Side]> = []
    for seed in 0..<200 {
      var dice = Dice(seed: UInt64(seed))
      let order = Trial(Life.pair, starts: Life.start, using: &dice).order
      #expect(order.count == 10)
      #expect(order.count { $0 == .first } == 5)
      orders.insert(order)
    }
    #expect(orders.count > 100)
  }

  @Test func itStartsTomorrowAndEndsAfterTenNights() {
    var life = Life()
    life.start()
    #expect(life.trials.latest(life.around) == .waiting)
    #expect(life.trials.today(life.around) == nil)
    #expect(life.trials.resultsDay(life.around) == life.night(11))
    life.live(to: 6)
    #expect(life.trials.latest(life.around) == .running)
    let count = life.trials.running(life.around)?.count(on: life.around.today, in: life.calendar)
    #expect(count?.day == 6)
    #expect(count?.of == 10)
    #expect(life.trials.today(life.around) != nil)
    life.live(to: 11)
    #expect(life.trials.latest(life.around) == .ready)
    #expect(life.trials.today(life.around) == nil)
    #expect(life.trials.running(life.around) == nil)
  }

  @Test func theDayLastsUntilTheAppsOpen() {
    var life = Life()
    life.be(3, .init(3, 0))
    #expect(life.around.today == life.night(2))
    life.be(3, .init(7, 0))
    #expect(life.around.today == life.night(3))
    life.be(3, .init(23, 59))
    #expect(life.around.today == life.night(3))
    life.around.usual = nil
    life.be(3, .init(4, 59))
    #expect(life.around.today == life.night(2))
    life.be(3, .init(5, 0))
    #expect(life.around.today == life.night(3))
  }

  @Test func someoneWhoSleepsByDay() {
    var life = Life(lock: .init(9, 0), unlock: .init(17, 0))
    life.be(3, .init(8, 0))
    #expect(life.around.today == life.night(2))
    life.be(3, .init(13, 0))
    #expect(life.around.today == life.night(2))
    life.be(3, .init(17, 30))
    #expect(life.around.today == life.night(3))
  }

  @Test func aNightWithNoLockIsStillADay() {
    var life = Life()
    let third = life.night(3).weekday(in: life.calendar)
    life.around.usual?.byWeekday[third] = nil
    for (day, hour) in [(3, 10), (3, 18), (3, 23), (4, 3)] {
      life.be(day, .init(hour, 0))
      #expect(life.around.today == life.night(3))
    }
    life.be(4, .init(8, 0))
    #expect(life.around.today == life.night(4))
  }

  @Test func everyDayComesOnceOverBothClockChanges() {
    for (zone, from) in [
      ("America/New_York", Night(year: 2027, month: 3, day: 9)),
      ("America/New_York", Night(year: 2027, month: 11, day: 3)),
      ("Australia/Lord_Howe", Night(year: 2027, month: 4, day: 1)),
    ] {
      var life = Life(zone: zone)
      var dice = Dice(seed: 1)
      let trial = Trial(Life.pair, starts: from, using: &dice)
      let days = (0..<10).map { life.night($0, from: from) }
      #expect(Set(days).count == 10)
      #expect(days.map { trial.side(on: $0, in: life.calendar) } == trial.order)
      #expect(trial.side(on: life.night(10, from: from), in: life.calendar) == nil)
      life.be(0)
    }
  }

  @Test func aDayLeftOutIsMadeUpAtTheEnd() {
    var life = Life()
    life.start()
    life.live(to: 4)
    let side = life.trials.all[0].order[3]
    life.send(.leaveTodayOut)
    life.send(.leaveTodayOut)
    let trial = life.trials.all[0]
    #expect(trial.leftOut == [life.night(4)])
    #expect(trial.order.count == 11)
    #expect(trial.order.last == side)
    #expect(life.trials.today(life.around) == nil)
    #expect(life.trials.resultsDay(life.around) == life.night(12))
    life.be(5)
    let count = life.trials.all[0].count(on: life.around.today, in: life.calendar)
    #expect(count?.day == 4)
    #expect(count?.of == 10)
  }

  @Test func neverMoreThanFourteenDays() {
    var life = Life()
    life.start()
    for day in 1...6 {
      life.live(to: day)
      life.send(.leaveTodayOut)
    }
    #expect(life.trials.all[0].order.count == 14)
    #expect(life.trials.all[0].count(on: life.night(14), in: life.calendar)?.of == 8)
    life.live(to: 16)
    #expect(life.trials.latest(life.around) != .running)
  }

  @Test func endingKeepsTheNights() {
    var life = Life()
    life.start()
    life.live(to: 7)
    life.send(.end)
    #expect(life.trials.all[0].ended == .byThem)
    #expect(life.trials.all[0].sleeps.count == 6)
    #expect(life.trials.latest(life.around) == nil)
    life.start()
    #expect(life.trials.all.count == 2)
  }

  @Test func oneThatNeverBeganLeavesNothing() {
    var life = Life()
    life.start()
    life.send(.end)
    #expect(life.trials.all.isEmpty)
  }

  @Test func oneAtATime() {
    var life = Life()
    life.start()
    life.start()
    #expect(life.trials.all.count == 1)
  }

  @Test(arguments: [
    Situation.justTheLock, .troubleSleeping, .healthCaution, .newBaby, .hardTime, .ill, .away,
    .shifts, .ramadan,
  ]) func aChangeInLifeEndsIt(_ change: Situation) {
    var life = Life()
    life.start()
    life.live(to: 4)
    life.around.situation = change
    life.trials.look(at: life.around)
    #expect(life.trials.all[0].ended == .somethingChanged)
    #expect(life.trials.all[0].sleeps.count == 3)
    life.start()
    #expect(life.trials.all.count == 1)
  }

  @Test func aPauseEndsItAndAShortNightDoesNot() {
    var life = Life()
    life.start()
    life.live(to: 4)
    life.around.situation = [.veryShortNight, .somethingBig]
    life.trials.look(at: life.around)
    #expect(life.trials.all[0].ended == nil)
    life.around.paused = true
    life.trials.look(at: life.around)
    #expect(life.trials.all[0].ended == .somethingChanged)
  }

  @Test func resultsOutliveATrip() {
    var life = Life()
    life.start()
    life.live(to: 11)
    life.around.situation = .away
    life.trials.look(at: life.around)
    #expect(life.trials.latest(life.around) == .ready)
  }

  @Test func anAnswerThatCannotBeReadEndsNothingAndAllowsNothing() {
    var life = Life()
    life.start()
    life.live(to: 4)
    life.around.health = nil
    life.trials.look(at: life.around)
    #expect(life.trials.all[0].ended == nil)
    #expect(life.trials.today(life.around) == nil)
    life.around.health = .careful
    life.trials.look(at: life.around)
    #expect(life.trials.all[0].ended == .somethingChanged)
  }

  /// With every field filled in: one ended, one decided, one on, and a "Not now".
  @Test func savedAndReadBack() throws {
    var life = Life()
    life.send(.notNow)
    life.start()
    life.live(to: 5)
    life.send(.leaveTodayOut)
    life.send(.end)
    life.start()
    life.live(to: 16)
    life.send(.keep([.lateCoffee]))
    life.start()
    let all = life.trials.all
    #expect(life.trials.refused != nil)
    #expect(all.map(\.ended) == [.byThem, nil, nil])
    #expect(all.map(\.kept) == [nil, [.lateCoffee], nil])
    #expect(!all[0].leftOut.isEmpty && !all[0].sleeps.isEmpty)
    let data = try JSONEncoder().encode(life.trials)
    #expect(try JSONDecoder().decode(Trials.self, from: data) == life.trials)
  }

  /// A thousand starts, a second apart: each day of the ten is as often the one as the other.
  @Test func theMomentMixesTheDaysFairly() {
    var firsts = Array(repeating: 0, count: 10)
    var orders: Set<[Trial.Side]> = []
    for second in 0..<1000 {
      var dice = Throw(at: Date(timeIntervalSince1970: 1_798_000_000 + Double(second)))
      let order = Trial(Life.pair, starts: Life.start, using: &dice).order
      orders.insert(order)
      for (day, side) in order.enumerated() where side == .first { firsts[day] += 1 }
    }
    #expect(firsts.allSatisfy { (430...570).contains($0) }, "\(firsts)")
    #expect(orders.count > 200)
  }
}
