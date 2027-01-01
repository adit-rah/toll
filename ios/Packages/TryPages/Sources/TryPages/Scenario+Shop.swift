import Foundation
import Promises
import ShopRules

extension Scenario {
  public enum ShopState: String, CaseIterable, Sendable {
    /// Prices are in and nothing is theirs yet.
    case shop
    /// The mountain lake is up to be looked at, not theirs or theirs.
    case forSale = "for-sale"
    case owned
    /// They asked for the lake, and someone has yet to say yes.
    case awaited = "approval"
    /// Apple hasn't answered.
    case noPrices = "no-prices"
    case restored
    /// The next free window is 12 nights away.
    case earning

    func stand(_ snapshot: inout Snapshot) {
      let lake = WindowID(rawValue: "lake")
      var shelf = Shelf()
      if self != .noPrices {
        for product in ShopRules.Product.all {
          shelf.prices[product.key] = product == .every ? "$6.99" : "$1.99"
        }
      }
      switch self {
      case .shop, .noPrices: break
      case .earning: shelf.nightsToNext = 12
      case .forSale: snapshot.window = lake
      case .owned:
        shelf.held = [Held(lake, .bought)]
        snapshot.window = lake
      case .awaited:
        shelf.waiting = [ShopRules.Product.window(lake).key]
        snapshot.window = lake
      case .restored:
        shelf.held = [Held(lake, .bought)]
        shelf.restored = .found
      }
      snapshot.own[.shop] = shelf
    }
  }
}
