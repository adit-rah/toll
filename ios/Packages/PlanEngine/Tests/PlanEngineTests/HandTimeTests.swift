import Foundation
import Promises
import Testing

@testable import PlanEngine

/// A lock time set by hand in weeks with their own times is still theirs when those weeks end.
struct HandTimeTests {
  private func ramadan(_ world: World) -> Ramadan {
    Ramadan(
      first: world.night(2), suhoor: TimeOfDay(4, 30),
      backToSleep: TimeOfDay(5, 0), up: TimeOfDay(7, 0), lock: TimeOfDay(22, 30),
      secondLockName: "Back to sleep")
  }

  @Test func aLockTimeSetByHandDuringRamadanStays() async {
    let world = World()
    _ = await world.setUp()
    let wake = world.lock.usual()?.byWeekday[1]?.unlock
    #expect(await world.planner.send(.ramadan(ramadan(world)), at: world.at(1, 13)) == .done)
    _ = await world.planner.send(.setLine(.lock, TimeOfDay(23, 15), ends: nil), at: world.at(3, 13))
    #expect(await world.planner.send(.set(.ramadan, false), at: world.at(5, 13)) == .done)
    #expect(world.lockTime == TimeOfDay(23, 15))
    // The morning time there was suhoor, which is Ramadan's own.
    #expect(world.lock.usual()?.byWeekday[1]?.unlock == wake)
  }

  @Test func aLockTimeSetByHandOnShiftsStaysUnlessItIsADaytimeOne() async {
    for (hand, stays) in [(TimeOfDay(23, 15), true), (TimeOfDay(9, 0), false)] {
      let world = World()
      _ = await world.setUp()
      let before = world.lockTime
      let shifts = Shifts(
        byWeekday: Dictionary(uniqueKeysWithValues: (1...7).map { ($0, Shifts.Kind.night) }),
        times: [.night: .init(asleep: TimeOfDay(9, 30), awake: TimeOfDay(16, 0))],
        askEachDay: false)
      #expect(await world.planner.send(.shifts(shifts), at: world.at(1, 13)) == .done)
      _ = await world.planner.send(.setLine(.lock, hand, ends: nil), at: world.at(3, 18))
      #expect(await world.planner.send(.set(.shifts, false), at: world.at(5, 18)) == .done)
      #expect(world.lockTime == (stays ? hand : before))
    }
  }
}
