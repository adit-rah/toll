import Foundation
import Promises
import StandIns
import Testing

@testable import FriendsPages

@Suite struct FriendsBreakerTests {
  /// Only a clear "no" to the health question lets anything offer an earlier lock.
  @Test
  func noEarlierTimeIsOfferedBeforeTheHealthQuestion() {
    let now = at(18, 20)
    var unclear = now
    unclear.facts[.healthAnswer] = Fact(HealthAnswer.notAsked, source: .told, asOf: now.now)
    // The control: after a clear "no" there are earlier times.
    #expect(now.turnInTimes.count > 1)
    #expect(unclear.turnInTimes.count == 1)
  }

  @Test func aFriendsEarlierTimeIsNoYesBeforeTheHealthQuestion() {
    var now = at(18, 20) {
      $0.turnIns = [.init(friend: id(0), at: clock(22, 30), stage: .theyAsk)]
    }
    now.facts[.healthAnswer] = Fact(HealthAnswer.notAsked, source: .told, asOf: now.now)
    #expect(!draw(.turnInAsk, now).said.contains("Yes"))
    #expect(
      !tap(.tap("yes"), on: .turnInAsk, now)
        .contains(.send(.lock(.turnIn(clock(22, 30), with: id(0))))))
  }

  /// No lock runs over 14 hours, so a yes that would need one is one this phone can't keep. A friend
  /// an ocean away can ask for 5 pm here.
  @Test func noYesIsOfferedForALockThatWouldRunTooLong() {
    var now = at(14, 0) {
      $0.turnIns = [.init(friend: id(0), at: clock(17), stage: .theyAsk)]
    }
    let lock = clock(22)
    now.lock = LockStatus(
      .open, span: Span(lock: lock, unlock: lock.addingTimeInterval(9.5 * 3600)), apps: 3,
      unlocksLeft: nil, version: 1)
    // 5 pm to 7:30 am is 14 and a half hours, which the lock refuses.
    #expect(!draw(.turnInAsk, now).said.contains("Yes"))
  }
}
