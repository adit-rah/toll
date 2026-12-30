import Foundation
import Pages
import Promises
import ShopRules
import Words

extension ShopFeature {
  static func view(_ state: State, _ shop: Shop) -> Page {
    let words = ShopWords()
    let id = state.window ?? shop.inUse
    if let done = outcome(.windowView, of: .window(id), shop) { return done }
    let ownership = shop.shelf.ownership(id, at: shop.now.now)
    if shop.shelf.downloading.contains(id), shop.shelf.has(id) {
      return Page(
        .windowView, .whole, wayOut: .close, title: words.getting(shop.name(id)),
        lead: words.staysUntilReady(shop.name(shop.inUse)))
    }
    var main: PageButton?
    var others: [PageButton] = []
    var lead = words.about(id)
    switch ownership {
    case .free, .owned:
      if id != shop.inUse { main = PageButton("use", words.useNow, .main) }
    case .waitingForApproval:
      lead = words.waitingForApproval
    case .refunded:
      lead = words.staysUntilMorning
    case .notOwned, .trying:
      let lent = shop.now.friendsNow.lent?.window == id
      if !shop.shelf.tried.contains(id), shop.sells || lent {
        main = PageButton("try", words.tryTonight, .main)
      }
      if let price = shop.price(.window(id)) {
        others = [PageButton("buy", words.buy(price), .outline)]
      }
    }
    return Page(
      .windowView, .whole, wayOut: .close, title: shop.name(id), lead: lead,
      parts: [hours(state)], main: main, others: others,
      picture: .window(id, at: time(state.hour, shop)))
  }

  private static func hours(_ state: State) -> Part {
    let words = ShopWords()
    let names = [words.sixPM, words.tenPM, words.night, words.sevenAM]
    return .segments(
      id: "hour", zip(Hour.allCases, names).map { Choice($0.rawValue, $1) },
      chosen: state.hour.rawValue)
  }

  /// "Night" is half an hour into this person's own.
  static func time(_ hour: Hour, _ shop: Shop) -> TimeOfDay {
    switch hour {
    case .afternoon: return TimeOfDay(18)
    case .evening: return TimeOfDay(22)
    case .morning: return TimeOfDay(7)
    case .night:
      let weekday = shop.now.night.weekday(in: shop.now.calendar)
      let lock = shop.now.usual?.byWeekday[weekday]?.lock ?? TimeOfDay(23)
      return TimeOfDay(minutes: (lock.minutes + 30) % 1440)
    }
  }

  static func every(_ shop: Shop) -> Page {
    let words = ShopWords()
    if let done = outcome(.everyWindow, of: .every, shop) { return done }
    let missing = shop.shelf.missing
    guard !missing.isEmpty, shop.sells else { return list(shop).renamed(.everyWindow) }
    if shop.shelf.waiting.contains(Product.every.key) {
      return Page(
        .everyWindow, .list, wayOut: .close, title: words.every, lead: words.waitingForApproval,
        main: PageButton("done", words.shared.ok, .main))
    }
    let price = shop.price(.every)
    let tiles = Part.windows(
      id: "all", missing.map { WindowChoice($0, shop.name($0)) }, chosen: nil,
      showing: .pictures)
    return Page(
      .everyWindow, .list, wayOut: .close, title: words.every,
      lead: words.theRest(missing.count), parts: [tiles, .note(words.sleepIsFree)],
      main: price.map { PageButton("buy-every", words.buy($0), .main) },
      others: [PageButton("back", words.shared.notNow)])
  }

  /// What the last purchase of this came to, drawn where it was asked for.
  static func outcome(_ id: PageID, of product: Product, _ shop: Shop) -> Page? {
    guard let outcome = shop.shelf.outcome, outcome.item == product.key else { return nil }
    let words = ShopWords()
    let window: WindowID? = if case .window(let one) = product { one } else { nil }
    switch outcome.kind {
    case .unsaved:
      return Page(
        id, .list, wayOut: .close, title: words.couldntSave, lead: words.nothingUsed,
        main: PageButton("done", words.shared.ok, .main))
    case .bought:
      guard let window else {
        return Page(
          id, .list, wayOut: .close, title: words.everyIsYours, lead: words.onEveryPhone,
          main: PageButton("done", words.shared.done, .main))
      }
      return Page(
        id, .whole, wayOut: .close, title: words.isYours(shop.name(window)),
        lead: words.onEveryPhone,
        main: window == shop.inUse ? nil : PageButton("use", words.useNow, .main),
        others: [
          PageButton(
            "keep-mine", words.keep(shop.name(shop.inUse)), .outline)
        ], picture: .window(window, at: TimeOfDay(22)))
    case .waiting:
      return Page(
        id, .list, wayOut: .close, title: window.map { shop.name($0) } ?? words.every,
        lead: words.waitingForApproval, main: PageButton("done", words.shared.ok, .main))
    case .failed:
      return Page(
        id, .list, wayOut: .close, title: words.didntFinish, lead: words.ifCharged,
        main: shop.price(product).map { _ in
          PageButton("again", words.shared.tryAgain, .main)
        },
        others: [PageButton("done", words.shared.notNow)])
    }
  }
}
