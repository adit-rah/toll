import Foundation
import Pages
import Promises
import ShopRules
import Words

/// The shop: see a window at your own hour, try it for a night, buy it, or keep a free one.
public enum ShopFeature: Feature {
  public static let pages: [PageID] = [
    .windows, .windowView, .everyWindow, .freeWindow, .giftUnsent, .restoredWindows,
  ]

  public struct State: Sendable, Equatable {
    /// The one being looked at.
    var window: WindowID?
    var hour = Hour.evening
    /// It's being chosen as the free one.
    var choosingFree = false
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let shop = Shop(now)
    // Asking Apple for what's theirs sells nothing, so it's answered at any hour.
    if id == .restoredWindows { return restored(shop) }
    if let until = shop.closedUntil { return closed(id, until, shop) }
    switch id {
    case .windowView: return view(state, shop)
    case .everyWindow: return every(shop)
    case .freeWindow: return free(state, shop)
    case .giftUnsent: return unsent(shop)
    default: return list(shop)
    }
  }

  private static func closed(_ id: PageID, _ until: Date, _ shop: Shop) -> Page {
    let words = ShopWords()
    let time = shop.now.calendar.dateComponents([.hour, .minute], from: until)
    return Page(
      id, .whole, title: words.closedUntil(TimeOfDay(time.hour ?? 0, time.minute ?? 0)),
      lead: words.inTheMorning, main: PageButton("ok", words.shared.ok, .main))
  }
}

/// The hours a window can be looked at.
enum Hour: String, CaseIterable, Sendable {
  case afternoon, evening, night, morning
}

/// What the pages read: the shelf, and the little of the night the shop is told.
struct Shop {
  let now: Snapshot
  let shelf: Shelf

  init(_ now: Snapshot) {
    self.now = now
    shelf = now.own[.shop] ?? Shelf()
  }

  var closedUntil: Date? {
    let hours = Opening.hours(
      at: now.now, lock: now.lock, usual: now.usual, calendar: now.calendar)
    if case .closed(let until) = hours { return until }
    return nil
  }

  /// After a very short night nothing is priced or offered.
  var sells: Bool { !now.situation.contains(.veryShortNight) }

  func price(_ product: Product) -> String? { sells ? shelf.price(product) : nil }

  var inUse: WindowID { now.window }

  func name(_ id: WindowID) -> Phrase {
    SharedWords().windowName(id) ?? SharedWords().rooftops
  }
}
