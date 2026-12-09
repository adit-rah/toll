import Foundation

extension Copy {
  /// The purchase sheet (the design canvas): the free nights' facts, what it keeps, the price.
  public enum Purchase {
    public static let eyebrow = "Your free nights"
    public static let title = "Keep your nights."
    public static let benefits = [
      "Every night, for good", "No subscription, ever", "No account",
      "No servers. We never see your data",
    ]
    public static let once = "once"
    /// In the price's place until StoreKit has said it.
    public static let onePurchase = "One purchase"
    public static let keep = "Keep it"
    public static let restore = "Restore purchase"
    public static let notNow = "Not now"
    public static let footnote = "Without it, nothing is blocked. Everything you set up stays."

    /// After buying (#77; founders, 21 Nov), and under it what happens now (#129).
    public static let doneTitle = "Every night is yours"
    public static let doneLine = "\(name) keeps locking your apps every night."
    public static let done = "Done"
    public static let pendingTitle = "Waiting for approval"
    /// During the trial nothing is off yet (#48).
    public static let pendingTrialBody =
      "Someone in your family group needs to approve this. Your free nights continue until then."
    /// Over Welcome, before the free nights have started (D133).
    public static let pendingSetupBody =
      "Someone in your family group needs to approve this. You can use your free nights until then."
    public static let pendingBody =
      "Someone in your family group needs to approve this. \(name) turns back on as soon as they do."
    /// The App Store refused the purchase.
    public static let failedTitle = "The purchase didn't go through"
    public static let failedBody =
      "Nothing was charged. Check your payment details in Settings › Apple Account, then try again."
    /// The App Store gave no purchase to buy: offline, or not set up in App Store Connect yet.
    /// Apple's payment sheet never showed, so nothing here is about payment.
    public static let unansweredTitle = "The App Store didn't answer"
    public static let unansweredBody =
      "Nothing was charged. Check you're online, then try again in a minute."
    /// A transaction that couldn't be verified (#202): the app can't know whether it was charged,
    /// and restoring never charges.
    public static let unconfirmedTitle = "The purchase couldn't be confirmed"
    public static let unconfirmedBody =
      "If you were charged, restore the purchase. Restoring never charges."
    /// A restore the App Store didn't answer (#201). A restore never charges, so this says only
    /// what to do.
    public static let restoreUnansweredBody = "Check you're online, then try again in a minute."
    public static let tryAgain = "Try again"
    public static let restoreNoneTitle = "No purchase found"
    public static let restoreNoneBody =
      "This Apple Account hasn't bought \(name). If you used a different one, sign in with it in Settings, then restore again."
    public static let ok = "OK"
  }
}
