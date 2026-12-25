import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The rare screens as one set (#284, D161): each says its status in one short sentence, as
/// onboarding does (D152).
struct RareScreensTests {
  let now = date(2026, 11, 17, 15)

  /// Every empty, error and once-only screen's status line.
  var lines: [String] {
    [
      // Your sleep before the first night, and without Apple Health's sleep.
      Copy.Sky.empty, Copy.Trends.fromDusk, Copy.Trends.healthEmpty, Copy.Morning.healthEmpty,
      // Screen Time and location lost.
      Copy.Home.screenTimeOffDetail, Copy.Home.screenTimeOffCard, Copy.Setup.deniedFact,
      Copy.Setup.whileUsingFact, Copy.Setup.approximateFact,
      // A night without its apps, a build that can't save, a night that didn't lock.
      Copy.Home.recoveredCard, Copy.Home.appsLostCard, Copy.Home.readOnlyCard,
      Copy.Home.missedNightCard,
      // Each purchase outcome.
      Copy.Purchase.pendingTrialBody, Copy.Purchase.pendingSetupBody, Copy.Purchase.pendingBody,
      Copy.Purchase.failedBody, Copy.Purchase.restoreUnansweredBody,
      Copy.Purchase.unconfirmedBody, Copy.Purchase.restoreNoneBody, Copy.Purchase.doneLine,
      // Off: after the free nights, and turned off.
      Copy.Home.trialEnded, Copy.Home.trialEndedToday, Copy.TurnOff.untilTurnedOn,
      Copy.TurnOff.backOn(date(2026, 11, 24, 7, 15), now: now, calendar: london),
      Copy.TurnOff.skipsUsed(3),
    ]
  }

  @Test func eachSaysItInOneShortSentence() {
    for line in lines {
      #expect(RareLine.isShort(line), "\(line)")
    }
  }

  /// The one kept as two on purpose: that nothing was charged is said on its own (D152, the
  /// founders' call).
  @Test func nothingWasChargedStaysItsOwnSentence() {
    #expect(RareLine.sentences(Copy.Purchase.unansweredBody) == 2)
  }

  @Test func theRuleCounts() {
    #expect(RareLine.isShort("Your first star comes with your first locked night."))
    #expect(!RareLine.isShort("Location is off. Your night keeps its set times."))
    #expect(RareLine.isShort("$9.99 once, for good."))
    #expect(!RareLine.isShort(String(repeating: "word ", count: 17) + "end."))
    #expect(RareLine.sentences("") == 0)
  }
}
