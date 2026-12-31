import Foundation
import Pages
import Promises
import ShopRules

extension ShopFeature {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    let shop = Shop(now)
    switch input {
    case .choose(let part, let id):
      return choose(part, id, &state, shop)
    case .toggle("moving", let on):
      return [.send(.window(.movingDetails(on)))]
    case .tap(let id):
      return tap(id, on: page, &state, shop)
    default:
      return []
    }
  }

  private static func choose(
    _ part: String, _ id: String, _ state: inout State, _ shop: Shop
  ) -> [PageStep] {
    switch part {
    case "every": return seen(shop) + [.go(.everyWindow)]
    case "hour":
      state.hour = Hour(rawValue: id) ?? state.hour
      return []
    case "keep-one":
      state.window = WindowID(rawValue: id)
      state.choosingFree = true
      return []
    case "free", "sold", "all":
      state.window = WindowID(rawValue: id)
      state.hour = .evening
      return seen(shop) + [.go(.windowView)]
    default:
      return []
    }
  }

  /// A new look starts clean: what the last purchase came to has been seen. With no prices yet, it's
  /// also when Apple is asked for them again.
  private static func seen(_ shop: Shop) -> [PageStep] {
    (shop.shelf.outcome == nil ? [] : ask(.seen))
      + (shop.shelf.prices.isEmpty ? ask(.prices) : [])
  }

  private static func ask(_ ask: ShopAsk) -> [PageStep] {
    (try? [.send(.own(OwnCommand("shop", ask)))]) ?? []
  }

  private static func tap(
    _ id: String, on page: PageID, _ state: inout State, _ shop: Shop
  ) -> [PageStep] {
    let window = state.window ?? shop.inUse
    let buy = { (item: ShopItem) -> [PageStep] in [.send(.window(.buy(item)))] }
    switch id {
    case "ok": return [.close]
    case "restore":
      return [.send(.window(.restore))] + (page == .restoredWindows ? [] : [.go(.restoredWindows)])
    case "free":
      state.choosingFree = false
      return [.go(.freeWindow)]
    case "buy-tried": return buy(.window(shop.shelf.triedCard ?? window))
    case "buy": return buy(.window(window))
    case "buy-every": return buy(.every)
    case "again": return buy(page == .everyWindow ? .every : .window(window))
    case "use": return [.send(.window(.use(window)))] + seen(shop) + [.close]
    case "try": return [.send(.window(.tryTonight(window))), .close]
    case "keep": return [.send(.window(.choseFree(window)))]
    case "gift-unsent": return [.go(.giftUnsent)]
    case "keep-gift": return ask(.keepGift) + [.close]
    case "other":
      state.choosingFree = false
      return []
    case "later": return ask(.later) + [.close]
    case "back", "keep-mine", "done": return seen(shop) + [.close]
    default:
      guard id.hasPrefix("to-"), let friend = UUID(uuidString: String(id.dropFirst(3))) else {
        return []
      }
      return ask(.giveGift(to: friend)) + [.close]
    }
  }
}
