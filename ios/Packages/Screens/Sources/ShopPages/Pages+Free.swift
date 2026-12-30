import Foundation
import Pages
import Promises
import ShopRules
import Words

extension ShopFeature {
  /// A first friend's comes before one that nights earned.
  static func free(_ state: State, _ shop: Shop) -> Page {
    let words = ShopWords()
    let friendOwes = shop.now.friendsNow.mayChooseWindow
    let missing = shop.shelf.choosable
    if state.choosingFree, let window = state.window,
      shop.shelf.has(window) || shop.shelf.outcome?.kind == .unsaved,
      let done = outcome(.freeWindow, of: .window(window), shop)
    {
      return done
    }
    guard shop.sells, friendOwes || shop.shelf.freeToChoose > 0, !missing.isEmpty else {
      return list(shop).renamed(.freeWindow)
    }
    if state.choosingFree, let window = state.window, missing.contains(window) {
      return Page(
        .freeWindow, .whole, wayOut: .back, title: shop.name(window),
        lead: words.about(window),
        main: PageButton("keep", words.keep(shop.name(window)), .main),
        others: [PageButton("other", words.shared.back)],
        picture: .window(window, at: time(.evening, shop)))
    }
    let tiles = Part.windows(
      id: "keep-one", missing.map { WindowChoice($0, shop.name($0)) }, chosen: nil,
      showing: .grid)
    return Page(
      .freeWindow, .list, wayOut: .close, title: words.chooseOne,
      lead: friendOwes
        ? words.forAFriend : shop.shelf.isFreeBack ? words.freeIsBack : words.thirtyNights,
      parts: [tiles, .note(words.neverEnds)],
      others: [PageButton("later", words.chooseLater)])
  }

  /// What the home screen says of a gift with nobody to go to.
  public static func unsentTitle(_ window: WindowID) -> Phrase {
    let shared = SharedWords()
    return ShopWords().reachedNobody(shared.windowName(window) ?? shared.rooftops)
  }

  static func unsent(_ shop: Shop) -> Page {
    let words = ShopWords()
    guard let window = shop.shelf.stranded else { return list(shop).renamed(.giftUnsent) }
    let friends = shop.now.friendsNow.friends.filter { !$0.isQuiet }
    var parts: [Part] = friends.map {
      .button(PageButton("to-\($0.id.uuidString)", words.giveTo($0.name), .outline))
    }
    if !shop.shelf.has(window), !shop.shelf.isAwaited(window) {
      parts.append(.button(PageButton("keep-gift", words.keepForMyself, .outline)))
    }
    return Page(
      .giftUnsent, .list, wayOut: .close, title: words.reachedNobody(shop.name(window)),
      lead: shop.shelf.isStrandedUnsaved
        ? words.giftStillHere : friends.isEmpty ? words.keepOrWait : words.giveOrKeep,
      parts: parts,
      others: [PageButton("later", words.chooseLater)])
  }

  static func restored(_ shop: Shop) -> Page {
    let words = ShopWords()
    let (title, lead): (Phrase, Phrase?) =
      switch shop.shelf.restored {
      case nil: (words.restoring, nil)
      case .found: (words.restoredSome, nil)
      case .nothing: (words.nothingToRestore, words.noneBought)
      case .unreachable: (words.cantReach, nil)
      }
    return Page(
      .restoredWindows, .list, wayOut: .close, title: title, lead: lead,
      main: shop.shelf.restored == .unreachable
        ? PageButton("restore", words.shared.tryAgain, .main)
        : PageButton("done", words.shared.done, .main))
  }
}

extension Page {
  /// Another page's face, under the name it was asked for.
  func renamed(_ id: PageID) -> Page {
    Page(
      id, layout, wayOut: wayOut, title: title, lead: lead, parts: parts, main: main,
      others: others, picture: picture)
  }
}
