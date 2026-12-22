import Foundation

/// The App Store's localized prices once it answers (D34, D163): never written in the app, so a
/// price or a sale set in App Store Connect needs no build. Nil until StoreKit answers, and the
/// words say "one purchase" or "monthly" instead of a number.
public struct StorePrices: Equatable, Sendable {
  /// `Product.SubscriptionPeriod`: Monthly's length, so "a month" is StoreKit's too.
  public struct Period: Equatable, Sendable {
    public enum Unit: Sendable { case day, week, month, year }
    public var value: Int
    public var unit: Unit

    public init(value: Int, unit: Unit) {
      self.value = value
      self.unit = unit
    }

    public static let month = Period(value: 1, unit: .month)
  }

  public var legacy: String?
  public var monthly: String?
  public var period: Period?

  public init(legacy: String? = nil, monthly: String? = nil, period: Period? = nil) {
    self.legacy = legacy
    self.monthly = monthly
    self.period = period
  }

  public subscript(_ product: StoreProduct) -> String? {
    switch product {
    case .legacy: legacy
    case .monthly: monthly
    }
  }

  /// Both answered: nothing is left to ask the App Store for.
  public var complete: Bool { legacy != nil && monthly != nil }
}
