import Foundation
import Testing

@testable import TollCore

/// D163's screens, decided here: the choice wherever Dusk sells, Settings' rows about paying, the
/// words, and the morning Monthly lapses, one thing at a time as the free nights' end is.
struct PlanChoiceTests {
  let prices = StorePrices(legacy: "$24.99", monthly: "$4.99", period: .month)
  let config = TollConfig.defaults
  let now = date(2026, 12, 15, 15)

  func trial(_ subscription: Subscription? = nil, legacy: Bool = false) -> TrialState {
    var trial = TrialState()
    trial.start = date(2026, 11, 1, 12)
    trial.purchased = legacy
    trial.subscription = subscription
    return trial
  }

  // MARK: The choice

  @Test func bothOptionsWithStoreKitsPrices() {
    let choice = PurchaseChoice(trial: trial(), prices: prices)
    #expect(choice.options.map(\.product) == [.legacy, .monthly])
    #expect(choice.options.map(\.title) == ["Legacy Edition", "Monthly"])
    #expect(choice.options.map(\.price) == ["$24.99 once", "$4.99 a month"])
    #expect(choice.options.map(\.amount) == ["$24.99", "$4.99"])
    #expect(choice.options.map(\.unit) == ["once", "a month"])
    #expect(choice.selected == .legacy)
    #expect(choice.button == "Buy Legacy Edition")
    #expect(!choice.warns)
    var monthly = choice
    monthly.choose(.monthly)
    #expect(monthly.button == "Subscribe")
  }

  @Test func beforeStoreKitAnswersWordsStandInForPrices() {
    let choice = PurchaseChoice(trial: trial(), prices: StorePrices())
    #expect(choice.options.map(\.price) == ["One purchase", "Renews each month"])
    #expect(choice.options.map(\.amount) == [nil, nil])
    #expect(
      Copy.Purchase.terms(StorePrices()).hasPrefix(
        "Monthly is charged to your Apple Account each month, and renews automatically"))
    #expect(Copy.Plans.both(StorePrices()) == "One purchase, or monthly")
    #expect(!Copy.Purchase.summary(.monthly, StorePrices()).contains("$"))
  }

  /// Monthly on: it can't be chosen again, Legacy Edition is, and the sheet warns before buying.
  @Test func aSubscriberIsWarnedBeforeBuyingLegacyEdition() {
    let on = Subscription(status: .active, until: date(2027, 1, 15, 9))
    var choice = PurchaseChoice(trial: trial(on), prices: prices, selected: .monthly)
    #expect(choice.selected == .legacy)
    #expect(choice.options.last?.current == true)
    #expect(choice.warns)
    choice.choose(.monthly)
    #expect(choice.selected == .legacy)
    // Cancelled, it won't charge again: nothing to warn about.
    var cancelled = on
    cancelled.renews = false
    #expect(!PurchaseChoice(trial: trial(cancelled), prices: prices).warns)
    // Retrying a failed renewal, it may still charge.
    let retry = Subscription(status: .billingRetry, until: now - 3600)
    #expect(PurchaseChoice(trial: trial(retry), prices: prices).warns)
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
    #expect(Copy.Purchase.summary(.legacy, prices) == "Legacy Edition, $24.99 once.")
    #expect(Copy.Plans.per(.init(value: 3, unit: .month)) == "every 3 months")
  }

  /// Every "No subscription" is gone (D163), and no line shames a choice.
  @Test func noLineSaysNoSubscription() {
    let lines =
      Copy.Purchase.benefits + [
        Copy.Setup.offerDetail(prices), Copy.Setup.offerUsedDetail("Nov 14", prices),
        Copy.Setup.freeUntil("Dec 21", prices), Copy.Setup.freeNightsEnded,
        Copy.Purchase.footnote, Copy.Plans.both(prices),
      ]
    for line in lines {
      #expect(!line.lowercased().contains("no subscription"), "\(line)")
      #expect(!line.contains("!"), "\(line)")
    }
    #expect(Copy.Setup.offerDetail(prices) == "Then $24.99 once, or $4.99 a month.")
  }

  /// The new status lines keep the rare screens' rule (D161), and name the app.
  @Test func theNewStatusLinesAreShort() {
    #expect(
      Copy.Plans.unchecked(since: "Dec 10")
        == "Dusk hasn't been able to check your subscription since Dec 10.")
    #expect(
      Copy.Plans.billingCard(until: "Dec 20")
        == "Apple couldn't renew your subscription; Dusk stays on until Dec 20.")
    for line in [
      Copy.Plans.offEnded, Copy.Plans.offEndedToday, Copy.Plans.billingOff,
      Copy.Plans.unchecked(since: "Dec 10"), Copy.Plans.billingCard(until: "Dec 20"),
      Copy.Purchase.monthlyStaysOn, Copy.Purchase.monthlyStillOn,
    ] {
      #expect(RareLine.isShort(line), "\(line)")
    }
  }

  // MARK: Settings

  /// In US English, so a date reads "Jan 15" whatever the machine's locale.
  var us: Calendar {
    var calendar = london
    calendar.locale = Locale(identifier: "en_US")
    return calendar
  }

  func plan(_ trial: TrialState, at now: Date? = nil) -> PlanSnapshot {
    var s = setUp()
    s.trial = trial
    return PlanSnapshot(state: s, prices: prices, now: now ?? self.now, calendar: us)
  }

  @Test func settingsSaysWhatThePersonHas() {
    let free = plan(trial())
    #expect(free.have == .freeNights)
    #expect(free.offers)
    #expect(!free.manage)
    #expect(free.restore)

    let bought = plan(trial(legacy: true))
    #expect(bought.have == .legacy)
    #expect(bought.title == "Legacy Edition")
    #expect(!bought.offers && !bought.manage && !bought.restore)

    let on = Subscription(status: .active, until: date(2027, 1, 15, 9))
    let monthly = plan(trial(on))
    #expect(monthly.title == "Monthly")
    #expect(monthly.detail == "Renews Jan 15")
    #expect(monthly.manage)
    #expect(!monthly.offers)
    #expect(monthly.legacy == "$24.99 once", "a subscriber's way to Legacy Edition")

    var cancelled = on
    cancelled.renews = false
    #expect(plan(trial(cancelled)).detail == "Ends Jan 15")
  }

  /// Bought Legacy Edition with Monthly still renewing: said under Manage subscription.
  @Test func bothAtOnceIsSaid() {
    let on = Subscription(status: .active, until: date(2027, 1, 15, 9))
    let both = plan(trial(on, legacy: true))
    #expect(both.have == .legacy)
    #expect(both.manage)
    #expect(both.manageDetail == "Monthly still renews Jan 15")
  }

  @Test func monthlysTroublesAreRows() {
    let grace = Subscription(status: .billingGrace, until: date(2026, 12, 20, 9))
    #expect(plan(trial(grace)).detail == "Apple couldn't renew it; on until Dec 20")
    let retry = plan(trial(Subscription(status: .billingRetry, until: now - 3600)))
    #expect(retry.detail == "Apple couldn't renew it")
    #expect(retry.manage)
    #expect(!retry.offers)
    let unchecked = plan(trial(Subscription(status: .active, until: date(2026, 12, 1, 9))))
    #expect(unchecked.detail == "Not checked since Dec 1")
    let ended = plan(trial(Subscription(status: .expired, until: date(2026, 12, 1, 9))))
    #expect(ended.detail == "Ended Dec 1")
    #expect(ended.offers)
    #expect(!ended.manage)
  }

  /// Nothing sold at night, for either (D33, D133): the links wait for the day.
  @Test func noPriceAtNight() {
    let night = date(2026, 12, 15, 23)
    #expect(!plan(trial(), at: night).offers)
    let on = Subscription(status: .active, until: date(2027, 1, 15, 9))
    #expect(plan(trial(on), at: night).legacy == nil)
    #expect(plan(trial(on), at: night).manage, "managing isn't selling")
  }
}
