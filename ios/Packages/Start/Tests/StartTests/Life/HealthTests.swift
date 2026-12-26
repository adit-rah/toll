import Foundation
import Promises
import Testing

/// What a health answer rules out stays ruled out, whatever becomes of the file it's kept in.
@MainActor @Suite struct HealthTests {
  /// Answered "I have epilepsy", then a file for the plan that can't be read, and a locked night.
  @Test func aYesStillHoldsWhenThePlanCannotBeRead() async throws {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.open(PageID("health-check"))
    await someone.act(.choose("conditions", "epilepsy"))
    await someone.tap("some")
    someone.wait(till: 23, 30)
    await someone.front()
    try Data("{".utf8).write(to: someone.iPhone.folder.appendingPathComponent("plan.json"))
    await someone.launch()
    await someone.act(.choose("night", "sleep-help"))
    #expect(someone.pageID.rawValue == "cant-sleep")
    #expect(someone.page?.shown.contains { $0.contains("Get up") } == false)
  }

  /// "Lock my apps, nothing else", then a new iPhone set up from a backup of the old one.
  @Test func justTheLockStillHoldsOnANewIPhone() async {
    let old = Someone()
    var dice = LifeDice(state: 1)
    await old.launch()
    for id in ["begin", "type", "use", "lock-only", "just-lock"] { await old.tap(id) }
    await old.setUp(&dice, from: true)
    let new = Someone(on: old.iPhone.restored())
    await new.launch()
    new.wait(till: 12)
    await new.front()
    new.open(PageID("your-plan"))
    #expect(new.pageID.rawValue == "your-plan")
    #expect(new.page?.shown.contains("Dim the lights") == false)
  }
}
