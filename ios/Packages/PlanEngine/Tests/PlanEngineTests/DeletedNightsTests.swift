import Foundation
import Promises
import Testing

@testable import PlanEngine

@Suite struct DeletedNightsTests {
  /// The nights stay in Apple Health and are all offered again, at any hour.
  @Test(arguments: [1, 8, 10, 14, 21], ["asleep", "awake", "everything"])
  func whatWasDeletedNeverComesBack(_ hour: Int, _ what: String) async {
    let world = World()
    var nights = await world.setUp()
    nights.append(world.sleep(0, TimeOfDay(0, 40), TimeOfDay(7)))
    let now = world.at(1, hour)
    world.planner.read(nights: nights, at: now)
    let command: PlanCommand =
      what == "everything" ? .forgetEverything : .forget(fact: what)
    _ = await world.planner.send(command, at: now)
    // A nap or a lie-in already begun, which ends after the deleting.
    let begun = SleepDay(
      asleep: now - 3600, wake: now + 3600, zone: nights[0].zone, from: .sleep)
    world.planner.read(nights: nights + [begun], at: now + 7200)
    #expect(world.planner.read(at: now + 7200) { $0.state.days } == [], "\(hour):00")
  }

  @Test func nightsSleptAfterwardsAreReadAsBefore() async {
    let world = World()
    let nights = await world.setUp()
    _ = await world.planner.send(.forget(fact: "asleep"), at: world.at(1, 8))
    let later = world.sleep(1, TimeOfDay(23), TimeOfDay(7))
    world.planner.read(nights: nights + [later], at: world.at(2, 8))
    #expect(world.planner.read(at: world.at(2, 8)) { $0.state.days } == [later])
    #expect(world.planner.plan(at: world.at(2, 8)) != nil)
  }
}
