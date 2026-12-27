import Promises
import Testing

/// The lock time passes with Tonight on screen, and iPhone never calls the lock's timer.
@MainActor @Suite struct DueTests {
  @Test func homeStillOffersAWayToLock() async {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: 22)
    await someone.front()
    someone.show(.tonight)
    someone.iPhone.set { $0.timers = [:] }
    someone.wait(minutes: 65)
    #expect(!someone.iPhone.isShut)
    #expect(someone.page?.shown.contains("Your apps are already locked.") == false)
    #expect(!someone.controls.isEmpty)
  }
}
