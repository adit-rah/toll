import Foundation
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct UnreadablePlanTests {
  private func unreadable(_ state: LockState? = nil, at time: Date) -> Snapshot {
    var now = state.map { Snapshot.standIn(at: TimeOfDay(20, 0), state: $0) } ?? at(20, 0)
    now.now = time
    now.planState = .unreadable
    return now
  }

  @Test func homeSaysSoAndOffersToTryAgain() {
    let now = unreadable(at: moment(20, 0))
    let page = home(now)
    #expect(
      page.texts.contains(
        "Your plan can’t be read right now. Your apps still lock at 11:10 pm."))
    #expect(page.buttons.contains("Try again"))
    var state = Home.State()
    let steps = Home.tap(.tap("read-plan"), on: .tonight, &state, now)
    #expect(steps.count == 1)
    #expect(Home.tap(.tap("read-plan"), on: .tonight, &state, now).isEmpty)
  }

  @Test func noLockTimeIsGivenWhenNothingWillLock() {
    let texts = home(unreadable(.broken(.accessOff), at: moment(20, 0))).texts
    #expect(texts.contains("Your plan can’t be read right now."))
    #expect(!texts.contains { $0.contains("still lock") })
  }

  @Test func aPlanThatIsBeingReadIsNotAProblem() {
    var now = at(20, 0)
    now.planState = .reading
    #expect(!home(now).texts.contains { $0.contains("can’t be read") })
  }
}
