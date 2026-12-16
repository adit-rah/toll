import Foundation

extension Copy {
  /// The purchase sheet (the design canvas): the free nights' facts, the choice of Legacy
  /// Edition or Monthly (D163), what both keep, the subscription's terms.
  public enum Purchase {
    public static let eyebrow = "Your free nights"
    public static let title = "Keep your nights."
    /// The way to the choice, from Settings' free nights.
    public static let keep = "Keep it"
    /// The main button, by the option chosen.
    public static func buy(_ product: StoreProduct) -> String {
      product == .legacy ? "Buy \(Plans.legacy)" : "Subscribe"
    }
    /// Beside the main button, what it buys (App Store guideline 3.1.2: the title, its length and
    /// price, and that it renews): "Monthly, $4.99 a month, renews until you cancel."
    public static func summary(_ product: StoreProduct, _ prices: StorePrices) -> String {
      switch product {
      case .legacy: "\(Plans.legacy), \(prices.legacy.map { "\($0) once" } ?? "one purchase")."
      case .monthly:
        prices.monthly == nil
          ? "\(Plans.monthly), \(Plans.renewing(prices)) until you cancel."
          : "\(Plans.monthly), \(Plans.price(.monthly, prices)), renews until you cancel."
      }
    }
    /// The subscription's terms (3.1.2), in the scrolling content under the choice.
    public static func terms(_ prices: StorePrices) -> String {
      let charged =
        prices.monthly.map {
          "is \($0) \(Plans.per(prices.period)), charged to your Apple Account,"
        }
        ?? "is charged to your Apple Account \(Plans.each(prices.period)),"
      return
        "\(Plans.monthly) \(charged) and renews automatically until you cancel. Cancel at least a day before it renews, in Settings › Apple Account › Subscriptions."
    }
    public static let termsOfUse = "Terms of Use"
    public static let privacyPolicy = "Privacy Policy"
    /// Before buying Legacy Edition with Monthly on, and after (D163): nobody pays twice without
    /// knowing.
    public static let monthlyStaysOn =
      "\(Plans.monthly) keeps renewing after this purchase until you cancel it."
    public static let monthlyStillOn = "\(Plans.monthly) still renews until you cancel it."
    /// Monthly while it's the person's, on its option.
    public static let current = "Yours now"
    public static let restore = "Restore purchase"
    public static let notNow = "Not now"
    /// What either keeps and what happens without: one footnote, so the offer fits its sheet
    /// with the terms whole (D163).
    public static let footnote =
      "No account. No servers. We never see your data. Without Legacy Edition or Monthly, nothing is locked, and everything you set up stays."

    /// After buying (#77; founders, 21 Nov), and under it what happens now (#129).
    public static let doneTitle = "Every night is yours"
    public static let doneLine = "\(name) keeps locking your apps every night."
    public static let done = "Done"
    public static let pendingTitle = "Waiting for approval"
    /// During the trial nothing is off yet (#48). One sentence each, as on onboarding (D152).
    public static let pendingTrialBody =
      "Your free nights continue until someone in your family approves it."
    /// Over setup's deal, before the free nights have started (D133, D165).
    public static let pendingSetupBody =
      "Your free nights work until someone in your family approves it."
    /// Over setup's deal with the free nights used: nothing was on to turn back on (D165).
    public static let pendingUsedSetupBody =
      "\(name) turns on once someone in your family approves it."
    public static let pendingBody = "\(name) turns back on once someone in your family approves it."
    /// Ask to Buy's line: over setup's deal, by what the deal said of the free nights; elsewhere,
    /// by whether they still run (D133, D165).
    public static func pending(deal: SetupEntry.Deal?, entitled: Bool) -> String {
      switch deal {
      case .fresh: pendingSetupBody
      case .used: pendingUsedSetupBody
      case nil: entitled ? pendingTrialBody : pendingBody
      }
    }
    /// The App Store refused the purchase.
    public static let failedTitle = "The purchase didn't go through"
    public static let failedBody = "Check your payment details in Settings › Apple Account."
    /// The App Store gave no purchase to buy: offline, or not set up in App Store Connect yet.
    /// Apple's payment sheet never showed, so nothing here is about payment; that nothing was
    /// charged is said first, on its own (D152, founders' call).
    public static let unansweredTitle = "The App Store didn't answer"
    public static let unansweredBody = "Nothing was charged. Check you're online, then try again."
    /// A transaction that couldn't be verified (#202): the app can't know whether it was charged,
    /// and restoring never charges.
    public static let unconfirmedTitle = "The purchase couldn't be confirmed"
    public static let unconfirmedBody =
      "If you were charged, restore the purchase, which never charges."
    /// A restore the App Store didn't answer (#201). A restore never charges, so this says only
    /// what to do.
    public static let restoreUnansweredBody = "Check you're online, then try again."
    public static let tryAgain = "Try again"
    public static let restoreNoneTitle = "No purchase found"
    public static let restoreNoneBody =
      "If you bought or subscribed with another Apple Account, sign in with that one in Settings."
    public static let ok = "OK"
  }
}
