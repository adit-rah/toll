import Foundation

/// The choice wherever Dusk sells (D163): Legacy Edition and Monthly, each at StoreKit's price,
/// one main button for the one chosen. Nothing is sold at night or while anything is locked
/// (`Selling`), for either.
public struct PurchaseChoice: Equatable, Sendable {
  public struct Option: Equatable, Sendable, Identifiable {
    public var product: StoreProduct
    public var title: String
    /// "$24.99 once", "$4.99 a month": what VoiceOver reads.
    public var price: String
    /// StoreKit's price alone, nil until it answers, over `unit` ("once", "a month").
    public var amount: String?
    public var unit: String
    public var detail: String
    /// Monthly while it's the person's: shown with its words, not chosen.
    public var current: Bool
    public var id: StoreProduct { product }
  }

  public var options: [Option]
  public var selected: StoreProduct
  /// Monthly will charge again: buying Legacy Edition doesn't cancel it, so the sheet says so
  /// before the purchase and after it, with Manage subscription.
  public var monthlyStaysOn: Bool

  /// Monthly first and chosen unless asked otherwise (D164); with Monthly the person's own, it
  /// can't be chosen again, and Legacy Edition is the one to buy.
  public init(trial: TrialState, prices: StorePrices, selected: StoreProduct? = nil) {
    let current = trial.subscription?.charges == true
    monthlyStaysOn = current
    options = Self.order.map { product in
      Option(
        product: product, title: Copy.Plans.title(product),
        price: Copy.Plans.price(product, prices), amount: prices[product],
        unit: Copy.Plans.unit(product, prices), detail: Copy.Plans.detail(product),
        current: current && product == .monthly)
    }
    self.selected = current ? .legacy : selected ?? .monthly
  }

  static let order: [StoreProduct] = [.monthly, .legacy]

  /// Chosen: the main button buys it. Monthly can't be chosen while it's the person's.
  public mutating func choose(_ product: StoreProduct) {
    guard options.first(where: { $0.product == product })?.current != true else { return }
    selected = product
  }

  public var button: String { Copy.Purchase.buy(selected) }

  /// The warning shows while Legacy Edition is the one chosen and Monthly would go on.
  public var warns: Bool { monthlyStaysOn && selected == .legacy }
}
