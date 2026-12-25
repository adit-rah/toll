import Foundation
import Promises
import Testing

@testable import Trials

@Suite struct OfferTests {
  @Test func nothingUnknownIsTakenForANo() {
    var life = Life()
    #expect(life.trials.mayInvite(life.around))
    for health in [nil, HealthAnswer.notAsked, .careful] {
      life.around.health = health
      #expect(!life.around.mayTest)
      #expect(!life.trials.mayInvite(life.around))
      life.start()
      #expect(life.trials.all.isEmpty)
    }
  }

  @Test func itNeedsNightsFromATracker() {
    var life = Life()
    life.around.sleeps = nil
    #expect(!life.around.mayTest)
    life.around.sleeps = (1...6).map { life.sleep(-$0) }
    #expect(life.around.mayTest)
    #expect(!life.trials.mayInvite(life.around))
  }

  @Test func aboutOnceAMonth() {
    var life = Life()
    life.send(.notNow)
    life.be(29)
    #expect(!life.trials.mayInvite(life.around))
    life.be(30)
    #expect(life.trials.mayInvite(life.around))
    life.start()
    #expect(!life.trials.mayInvite(life.around))
  }

  @Test func neverWhileResultsWait() {
    var life = Life()
    life.start()
    life.live(to: 11)
    life.be(80)
    #expect(life.trials.latest(life.around) == .ready)
    #expect(!life.trials.mayInvite(life.around))
    life.send(.keep([]))
    #expect(life.trials.mayInvite(life.around))
  }

  @Test func theAppPicksTheOtherOne() {
    let lock = TimeOfDay(23, 10)
    let late = Picking(lock: lock, drinksCoffeeLate: true)
    #expect(late.pair(with: .lateCoffee) == Life.pair)
    #expect(late.pair(with: .brightLights).second?.habit == .lateCoffee)
    #expect(late.pair(with: nil) == Life.pair)
    let none = Picking(lock: lock)
    #expect(none.pair(with: .lateCoffee).second?.habit == .brightLights)
    #expect(none.pair(with: .brightLights).second == nil)
    #expect(none.pair(with: nil) == Pair(Change(.brightLights, at: .init(22, 0)), nil))
    let tried = Picking(lock: lock, drinksCoffeeLate: true, tried: [.lateCoffee, .brightLights])
    #expect(tried.pair(with: .reading).second == nil)
    #expect(tried.pair(with: nil) == Life.pair)
  }

  @Test func itNeverPicksAlcoholOrExercise() {
    for late in [true, false] {
      for theirs in [nil] + Habit.allCases.map(Optional.some) {
        let pair = Picking(lock: nil, drinksCoffeeLate: late).pair(with: theirs)
        for change in pair.changes where change.habit != theirs {
          #expect([.lateCoffee, .brightLights].contains(change.habit))
        }
      }
    }
  }

  @Test func timesFollowTheLock() {
    let lock = TimeOfDay(2, 30)
    #expect(Habit.lateCoffee.time(lock: lock) == .init(18, 10))
    #expect(Habit.lateCoffee.time(lock: lock, coffee: .init(13, 0)) == .init(13, 0))
    #expect(Habit.brightLights.time(lock: lock) == .init(1, 20))
    #expect(Habit.lateExercise.time(lock: .init(23, 10)) == .init(20, 0))
    #expect(Habit.reading.time(lock: lock) == nil)
  }
}
