import Foundation
import Promises
import Testing

/// With no room on the phone nothing locks that night, and every page says so truly.
@MainActor @Suite struct FullPhoneTests {
  /// Set up on a Tuesday evening, the phone full at 10 pm, and the app opened again.
  private func full() async -> Someone {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: 22)
    someone.iPhone.set { $0.isFull = true }
    await someone.front()
    return someone
  }

  /// Nothing is wrong with the settings, and choosing apps again wouldn't help.
  @Test func homeDoesNotAskForTheAppsAgain() async {
    let someone = await full()
    #expect(someone.page?.shown.contains("Choose your apps again.") == false)
  }

  @Test func lockNowDoesNotBlameANewerVersion() async {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: 22)
    someone.iPhone.set { $0.isFull = true }
    await someone.tap("lock-now")
    await someone.tap("lock")
    #expect(!someone.iPhone.isShut)
    #expect(someone.page?.shown.contains { $0.contains("newer") } == false)
  }

  @Test func appsLockAtTheNextLookOnceThereIsRoom() async {
    let someone = await full()
    someone.wait(till: 23, 5)
    someone.iPhone.set { $0.isFull = false }
    await someone.front()
    #expect(someone.iPhone.isShut)
  }

  @Test func urgentStillWorks() async {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: 23, 5)
    someone.iPhone.set { $0.isFull = true }
    await someone.act(.choose("night", "unlock"))
    await someone.act(.choose("need", "urgent"))
    #expect(!someone.iPhone.isShut)
  }
}
