import Foundation

extension Copy {
  /// Setup's deal (D165), after Dusk and before Fit Dusk to your sleep: that Dusk is paid, the free
  /// nights, what happens when they end, then the two options at StoreKit's prices (`Plans`) and
  /// the subscription's terms (`Purchase.terms`). Apple asks for the free nights' length, what
  /// stops and what must be paid before they start. One short sentence per line (D152); nothing
  /// shames a choice.
  public enum Deal {
    public static let title = "\(name) is paid"
    public static func free(nights: Int) -> String { "Your first \(nights) nights are free." }
    /// What stops, and that nothing is charged: the free nights need no payment details (P-2).
    public static let whenTheyEnd =
      "When they end, nothing is charged and \(name) turns off until you choose."
    /// This phone's or Apple ID's free nights, already used (D78).
    public static func used(_ day: String) -> String { "Your free nights ended \(day)." }
    public static let usedLine = Setup.freeNightsEnded
    /// Buys the option chosen above it, through Apple's payment sheet.
    public static let buyNow = "Buy now"
  }
}
