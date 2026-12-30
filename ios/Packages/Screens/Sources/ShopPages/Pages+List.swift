import Foundation
import Pages
import Promises
import ShopRules
import Words

extension ShopFeature {
  static func list(_ shop: Shop) -> Page {
    let words = ShopWords()
    var parts: [Part] = card(shop)
    // Above the windows, so it's read before anyone looks for a price.
    if shop.sells, shop.shelf.prices.isEmpty { parts.append(.note(words.cantReach)) }
    parts += [.heading(words.free), tiles("free", Catalog.free, shop)]
    let owned = Catalog.forSale.filter { shop.shelf.has($0) }
    if shop.sells {
      parts += [.heading(words.oneTime), tiles("sold", Catalog.forSale, shop)]
    } else if !owned.isEmpty {
      parts.append(tiles("sold", owned, shop))
    }
    if shop.sells, shop.shelf.freeToChoose > 0, !shop.shelf.choosable.isEmpty {
      parts.append(.button(PageButton("free", words.chooseAWindow, .outline)))
    } else if shop.sells, !shop.shelf.missing.isEmpty {
      parts.append(.words(words.nextFree(shop.shelf.nightsToNext)))
    }
    if !shop.shelf.missing.isEmpty, let price = shop.price(.every) {
      parts.append(.button(PageButton("every", words.everyFor(price), .outline)))
    }
    parts.append(
      .rows([
        Row("moving", words.movingDetails, end: .toggle(shop.shelf.movingDetails))
      ]))
    // The morning after a try, the answer takes the line under the title.
    return Page(
      .windows, .list, wayOut: .close, title: words.windows,
      lead: shop.shelf.triedCard == nil ? words.changeTheView : nil, parts: parts,
      others: [PageButton("restore", words.restore, .link)])
  }

  private static func card(_ shop: Shop) -> [Part] {
    let words = ShopWords()
    if let window = shop.shelf.stranded {
      return [
        .card(
          Card(
            title: words.reachedNobody(shop.name(window)),
            detail: shop.shelf.isStrandedUnsaved ? words.giftStillHere : nil, opens: "gift-unsent"))
      ]
    }
    if let refund = shop.shelf.refund, refund.leaves > shop.now.now {
      return [
        .card(
          Card(
            title: words.refunded(shop.name(refund.window)), detail: words.staysUntilMorning))
      ]
    }
    guard let tried = shop.shelf.triedCard, !shop.shelf.has(tried) else { return [] }
    var parts: [Part] = [
      .card(
        Card(
          title: words.tried(shop.name(tried)), detail: words.backTo(shop.name(shop.inUse))))
    ]
    if let price = shop.price(.window(tried)), !shop.shelf.isAwaited(tried) {
      parts.append(.button(PageButton("buy-tried", words.buy(price), .outline)))
    }
    return parts
  }

  private static func tiles(_ id: String, _ windows: [WindowID], _ shop: Shop) -> Part {
    let words = ShopWords()
    return .windows(
      id: id,
      windows.map { window in
        let detail: Phrase? =
          if window == shop.inUse {
            words.inUse
          } else {
            switch shop.shelf.ownership(window, at: shop.now.now) {
            case .owned: words.yours
            case .waitingForApproval: words.waiting
            case .notOwned, .refunded, .trying:
              shop.price(.window(window)).map { Phrase($0) }
            case .free: nil
            }
          }
        return WindowChoice(window, shop.name(window), detail: detail)
      }, chosen: windows.contains(shop.inUse) ? shop.inUse : nil, showing: .tiles)
  }
}
