import Foundation
import Promises
import Testing

@testable import SetupPages

/// What changes on the phone while setup is open.
@Suite struct ChangedMidwayTests {
  /// Whatever was answered and whichever page is open, nothing is asked, sent or promised. The one way
  /// on is to the lock and nothing else, once iPhone has said it can't give the plan.
  @Test(arguments: Setup.pages, [PlanState.reading, .unreadable])
  func noPageAsksWhileThePlanIsAway(_ page: PageID, _ plan: PlanState) async {
    let phone = await StartTests.atThePlan(typed: true, 23, 30)
    var now = phone.snapshot
    now.planState = plan
    var state = phone.state
    let drawn = Setup.page(page, state, now)
    guard drawn.title?.text == "Your plan" else {
      // These need no plan, and tell it nothing.
      let canGoOn: [PageID] = [.firstWindow, .widgetOffer, .widgetSteps]
      #expect((canGoOn + (plan == .unreadable ? [.justTheLock] : [])).contains(page))
      return
    }
    #expect(drawn.wayOut == .back)
    #expect(drawn.others.map(\.id) == (plan == .unreadable ? ["lock-only"] : []))
    for id in [
      "begin", "health", "type", "use", "use-found", "use-both", "answered", "lock-only", "go-on",
      "bed-set", "choose", "no-lock", "start", "tomorrow", "lock-now", "just-lock", "whole-plan",
      "offered", "alarm",
    ] {
      let steps = Setup.tap(.tap(id), on: page, &state, now)
      let goesOn = id == "lock-only" && plan == .unreadable
      #expect(steps == (goesOn ? [.go(.justTheLock)] : []), "\(id)")
    }
    #expect(state == phone.state)
  }

  /// The chosen apps are gone, or access is, between the page and the tap.
  @Test(arguments: [
    LockState.broken(.appsGone), .broken(.accessOff), .notSetUp(.apps), .notSetUp(.access),
  ])
  func lockNowNeverSaysGoodnightToAnOpenPhone(_ state: LockState) async {
    let phone = await StartTests.atThePlan(typed: true, 23, 30)
    await phone.tap("start")
    #expect(phone.page == .pastLock && phone.drawn.main?.id == "lock-now")
    var now = phone.snapshot
    now.lock = LockStatus(state, span: nil, apps: 0, unlocksLeft: 3, version: 1)
    #expect(Setup.tap(.tap("lock-now"), on: .pastLock, &phone.state, now).isEmpty)
    #expect(Setup.page(.pastLock, phone.state, now).main?.label.text == "Start without locking")
  }

  /// Left open past the unlock time, the old button locks nothing.
  @Test func lockNowTappedTooLateLocksNothing() async {
    let phone = await StartTests.atThePlan(typed: true, 23, 30)
    await phone.tap("start")
    phone.go(7, 8)
    let before = phone.sent.count
    await phone.tap("lock-now")
    #expect(phone.sent.count == before && phone.page == .pastLock)
    #expect(!phone.snapshot.lock.isLocked)
  }
}
