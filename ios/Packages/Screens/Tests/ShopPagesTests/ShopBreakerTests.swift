import Foundation
import Promises
import ShopRules
import Testing

@testable import ShopPages

@Suite struct ShopBreakerPages {
  @Test func afterAVeryShortNightNoPageSpeaksOfPaying() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let noon =
      calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12)) ?? .distantPast
    var now = Snapshot(
      now: noon, calendar: calendar,
      lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: nil, version: 1), sky: .toronto)
    now.own[.shop] = Shelf(prices: ["window.every": "$6.99", "window.lake": "$1.99"])
    now.situation = .veryShortNight
    let found = ShopFeature.pages.filter { $0 != .restoredWindows }.flatMap { id in
      ShopFeature.page(id, .init(), now).sentences.filter {
        $0.contains("You pay") || $0 == "One-time purchase"
      }.map { "\(id): \($0)" }
    }
    #expect(found == [])
  }
}
