import Foundation
import Promises

@testable import ShopRules

extension Made {
  static var view: ViewKept {
    let lake = WindowID(rawValue: "lake")
    return ViewKept(
      window: lake, trial: Trial(window: lake, until: later, before: .openSea, lent: true),
      tried: [lake], triedCard: lake, cardEnds: later, bought: ["window.lake"],
      refund: Refund(window: lake, leaves: later), waiting: ["window.rain": date],
      giving: [Giving(.gift(lake), to: UUID(), id: UUID(), transaction: "1", sent: true)],
      movingDetails: false,
      nights: nightCount, putOff: ["1"])
  }

  static var nightCount: NightCount {
    var count = NightCount(
      count: 31, recent: [Night(year: 2026, month: 12, day: 20)], used: 1)
    (count.returned, count.friendReturned) = (1, true)
    return count
  }
}
