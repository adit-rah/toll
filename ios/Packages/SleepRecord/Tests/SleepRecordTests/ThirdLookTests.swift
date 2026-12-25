import Foundation
import Promises
import Testing

@testable import SleepRecord

struct ThirdLookTests {
  /// Home at five, asleep until ten to eleven, awake for seventy minutes, then asleep past noon.
  @Test func aLaterStretchAfterNoonStillCountsForWhoeverBeganAtFive() {
    let up = at(10, 13, 15)
    let read = read([asleep(at(10, 5), at(10, 10, 50)), asleep(at(10, 12), up)])
    #expect(read.map(\.wake) == [up])
  }

  /// A day's sleep where the second stretch is the longer one.
  @Test func aShortFirstStretchByDayIsNotLost() {
    let down = at(10, 12, 30)
    let read = read([asleep(down, at(10, 15)), asleep(at(10, 16, 10), at(10, 21, 30))])
    #expect(read.map(\.asleep) == [down])
  }
}
