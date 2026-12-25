import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D163's screens, decided here: the choice wherever Dusk sells, Settings' rows about paying, the
/// words, and the morning Monthly lapses, one thing at a time as the free nights' end is.
struct PlanChoiceTests {
  let prices = StorePrices(legacy: "$24.99", monthly: "$4.99", period: .month)
  let now = date(2026, 12, 15, 15)

  func trial(_ subscription: Subscription? = nil, legacy: Bool = false) -> TrialState {
    var trial = TrialState()
    trial.start = date(2026, 11, 1, 12)
    trial.purchased = legacy
    trial.subscription = subscription
    return trial
  }

  // MARK: The choice

  @Test func beforeStoreKitAnswersWordsStandInForPrices() {
    #expect(
      Copy.Purchase.terms(StorePrices()).hasPrefix(
        "Monthly is charged to your Apple Account each month, and renews automatically"))
    #expect(Copy.Plans.both(StorePrices()) == "One purchase, or monthly")
    #expect(!Copy.Purchase.summary(.monthly, StorePrices()).contains("$"))
  }

  /// Guideline 3.1.2: the title, its length and price, that it renews until cancelled, and how
  /// to cancel, near the subscribe button and in the terms.
  @Test func theSubscriptionTermsSayWhatAppleAsks() {
    let summary = Copy.Purchase.summary(.monthly, prices)
    #expect(summary == "Monthly, $4.99 a month, renews until you cancel.")
    let terms = Copy.Purchase.terms(prices)
    for words in ["Monthly", "$4.99 a month", "renews automatically", "until you cancel", "Cancel"]
    {
      #expect(terms.contains(words), "\(words)")
    }
    #expect(Copy.Purchase.summary(.legacy, prices) == "Lifetime, $24.99 once.")
    #expect(Copy.Plans.per(.init(value: 3, unit: .month)) == "every 3 months")
  }

  /// Every "No subscription" is gone (D163), and no line shames a choice.
  @Test func noLineSaysNoSubscription() {
    let lines =
      [
        Copy.Deal.whenTheyEnd, Copy.Deal.usedLine,
        Copy.Setup.freeUntil("Dec 21", prices), Copy.Setup.freeNightsEnded,
        Copy.Purchase.footnote, Copy.Plans.both(prices),
      ]
    for line in lines {
      #expect(!line.lowercased().contains("no subscription"), "\(line)")
      #expect(!line.contains("!"), "\(line)")
    }
    #expect(Copy.Plans.both(prices) == "$24.99 once, or $4.99 a month")
  }

  /// The new status lines keep the rare screens' rule (D161), and name the app.
  @Test func theNewStatusLinesAreShort() {
    #expect(
      Copy.Plans.unchecked(since: "Dec 10")
        == "Dusk hasn't been able to check your subscription since Dec 10.")
    #expect(
      Copy.Plans.billingCard(until: "Dec 20")
        == "Apple couldn't renew your subscription; Dusk stays on until Dec 20.")
  }

  // MARK: Settings

  /// In US English, so a date reads "Jan 15" whatever the machine's locale.
  var us: Calendar {
    var calendar = london
    calendar.locale = Locale(identifier: "en_US")
    return calendar
  }
}
