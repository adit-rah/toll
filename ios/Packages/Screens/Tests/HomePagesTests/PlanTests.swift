import Foundation
import Promises
import StandIns
import Testing
import Words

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
    let row = page.rows.last
    #expect(row?.name.text == SharedWords(name: .current).planCantBeRead.text)
    #expect(row?.end == .button(Phrase("Try again")))
    // That apps still lock is what the big time says.
    #expect(page.said == "Apps lock at 11:10 pm")
    var state = Home.State()
    let steps = Home.tap(.tap("read-plan"), on: .tonight, &state, now)
    #expect(steps.count == 1)
    #expect(Home.tap(.tap("read-plan"), on: .tonight, &state, now).isEmpty)
  }

  @Test func noLockTimeIsGivenWhenNothingWillLock() {
    let page = home(unreadable(.broken(.accessOff), at: moment(20, 0)))
    #expect(page.rows.contains { $0.id == "read-plan" })
    #expect(page.said == "iPhone turned off access Locking is off")
  }

  @Test func aPlanThatIsBeingReadIsNotAProblem() {
    var now = at(20, 0)
    now.planState = .reading
    #expect(!home(now).rows.contains { $0.id == "read-plan" })
  }
}
