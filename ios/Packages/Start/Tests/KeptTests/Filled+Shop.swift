import Foundation
import Promises

@testable import ShopRules

extension Made {
  static var view: ViewKept {
    let lake = WindowID(rawValue: "lake")
    return ViewKept(
      window: lake, trial: Trial(window: lake, until: date, before: .openSea, lent: true),
      tried: [lake], triedCard: lake, cardEnds: date, bought: ["window.lake"],
      refund: Refund(window: lake, leaves: date), waiting: ["window.rain": date],
      giving: [Giving(.gift(lake), to: UUID(), id: UUID(), transaction: "1", sent: true)],
      movingDetails: false,
      sky: SkyPlace(
        city: "Somewhere", latitude: 45, longitude: -75, timeZone: "America/Toronto",
        snowyWinters: true, corrected: true), nights: nightCount, putOff: ["1"])
  }

  static var nightCount: NightCount {
    NightCount(count: 31, recent: [Night(year: 2026, month: 12, day: 20)], used: 1)
  }
}
