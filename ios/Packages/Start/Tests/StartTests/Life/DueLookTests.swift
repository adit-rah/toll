import Promises
import Testing

/// With the app open at the lock time and no timer from iPhone, the apps still shut.
@MainActor @Suite struct DueLookTests {
  private func due() async -> Someone {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: 22)
    await someone.front()
    someone.show(.tonight)
    someone.iPhone.set { $0.timers = [:] }
    someone.wait(minutes: 75)
    return someone
  }

  @Test func homesButtonShutsThem() async {
    let someone = await due()
    #expect(!someone.iPhone.isShut)
    await someone.tap("look")
    #expect(someone.iPhone.isShut)
  }

  /// What the open app sends by itself, as `LookTests` holds it to.
  @Test func theOpenAppsCommandShutsThem() async throws {
    let someone = await due()
    _ = await someone.host.carryOut(.send(.own(try OwnCommand("app", "tryAgain"))))
    #expect(someone.iPhone.isShut)
    #expect(someone.status.state != .due)
  }
}
