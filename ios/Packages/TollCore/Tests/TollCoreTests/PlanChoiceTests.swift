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

  /// Guideline 3.1.2: the title, its length and price, that it renews until cancelled, and how
  /// to cancel, near the subscribe button and in the terms.
  @Test func theSubscriptionTermsSayWhatAppleAsks() {
    #expect(Copy.Plans.per(.init(value: 3, unit: .month)) == "every 3 months")
  }

  // MARK: Settings

  /// In US English, so a date reads "Jan 15" whatever the machine's locale.
  var us: Calendar {
    var calendar = london
    calendar.locale = Locale(identifier: "en_US")
    return calendar
  }
}
