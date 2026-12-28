import Promises
import Testing

@testable import Trials

@Suite struct SomethingBigTests {
  @Test func noneIsOfferedWhileSomethingBigIsComing() {
    var life = Life()
    #expect(life.around.mayTest)
    life.around.situation = [.somethingBig]
    #expect(!life.around.mayTest)
    #expect(!life.trials.mayInvite(life.around))
  }

  @Test func itIsABreakInOneThatRuns() throws {
    var life = Life()
    life.send(.startUntilClear(Change(.lateCoffee, at: .init(14, 50))))
    life.live(to: 3)
    life.around.situation = [.somethingBig]
    life.be(4)
    life.trials.look(at: life.around)
    life.be(5)
    life.trials.look(at: life.around)
    let trial = try #require(life.trials.all.last)
    #expect(!trial.isOver)
    #expect(trial.leftOut == [life.night(4), life.night(5)])
  }
}
