import Foundation
import Pages
import Promises
import Testing
import Words

@testable import SetupPages

/// While the plan can't be read, setup asks nothing and nobody is sent through it again.
@Suite struct PlanAwayTests {
  private static func away(_ state: PlanState, _ phone: Phone) -> Snapshot {
    var now = phone.snapshot
    now.planState = state
    now.situation = []
    now.facts = Facts()
    return now
  }

  @Test(arguments: [PlanState.reading, .unreadable])
  func nothingIsAskedAndNothingIsSent(_ plan: PlanState) async {
    let phone = await SafetyTests.shortSleeper([.troubleSleeping], often: "less")
    let now = Self.away(plan, phone)
    #expect(Setup.unfinished(now).isEmpty)
    var fresh = now
    (fresh.own, fresh.usual) = (OwnState(), nil)
    #expect(Setup.unfinished(fresh).isEmpty)
    var state = Setup.start(.keepsUp, now)
    let page = Setup.page(.keepsUp, state, now)
    #expect(page.title?.text == "Your plan")
    #expect(page.says.contains("Your plan can’t be read right now.") == (plan == .unreadable))
    #expect(page.says.contains("Your apps still lock at 12:10 am.") == (plan == .unreadable))
    #expect((page.main?.label.text == "Try again") == (plan == .unreadable))
    for tap in [PageInput.choose("keeps", "losesTrack"), .tap("answered"), .tap("start")] {
      #expect(Setup.tap(tap, on: .keepsUp, &state, now).isEmpty)
    }
    guard
      case .send(.own(let command)) = Setup.tap(.tap("try-again"), on: .keepsUp, &state, now).first
    else {
      Issue.record("nothing was tried")
      return
    }
    #expect(command.read(as: String.self, for: "app") == "tryAgain")
  }

  /// The page was opened before the plan was in. What it knows must be on it before anything's told.
  @Test func whatTheySaidIsBackWithThePlan() async {
    let phone = await SafetyTests.shortSleeper([.losesTrack, .troubleSleeping], often: "less")
    phone.page = .keepsUp
    phone.state = Setup.start(.keepsUp, Self.away(.reading, phone))
    #expect(phone.ticked == ["losesTrack", "troubleSleeping"])
    await phone.tap("answered")
    #expect(phone.page == .howOften && phone.snapshot.situation.contains(.troubleSleeping))
  }

  @Test func aPausedLockIsNotPromised() async {
    let phone = await SafetyTests.shortSleeper([])
    var now = Self.away(.unreadable, phone)
    now.lock = LockStatus(
      .paused(.chosen, until: nil), span: now.lock.span, apps: 6, unlocksLeft: 3, version: 1)
    let page = Setup.page(.keepsUp, Setup.start(.keepsUp, now), now)
    #expect(!page.says.contains { $0.contains("still lock") })
  }
}
