import Foundation
import Promises
import Testing

@testable import SleepRecord

struct SecondLookTests {
  /// Four weeks of whole nights from one watch. Both ends move by up to an hour either way, in steps
  /// that don't move together.
  @Test(arguments: [45, 60, 75])
  func anOrdinarySleeperIsStillRead(spread: Int) {
    let steps = 2 * spread / 15 + 1
    let samples = (1...28).map { day in
      let start = (day * 5 % steps) * 15 - spread
      let end = (day * 7 % (steps + 2)) % steps * 15 - spread
      return asleep(
        at(day, 23, 30, month: 11).addingTimeInterval(Double(start) * 60),
        at(day + 1, 7, month: 11).addingTimeInterval(Double(end) * 60))
    }
    #expect(read(samples).count >= 7, "±\(spread) minutes")
  }

  /// Asleep by day, awake for seventy minutes, then asleep again. Every end is where it was.
  @Test(arguments: [(5, 0), (12, 30)])
  func theSecondHalfOfADaysSleepCounts(hour: Int, minute: Int) {
    let start = at(10, hour, minute)
    let woke = start.addingTimeInterval(5.5 * 3600)
    let back = woke.addingTimeInterval(70 * 60)
    let up = back.addingTimeInterval(75 * 60)
    #expect(read([asleep(start, woke), asleep(back, up)]).map(\.wake) == [up])
  }
}
