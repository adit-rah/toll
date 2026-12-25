import Foundation

extension Copy {
  /// Dusk's two ways to pay (D163), by the names App Store Connect gives them. Every price is
  /// StoreKit's (`StorePrices`), never written here; until it answers, words stand in its place.
  public enum Plans {
    /// "a month", from StoreKit's period: Monthly's length is App Store Connect's to say too.
    public static func per(_ period: StorePrices.Period?) -> String {
      let period = period ?? .month
      let unit =
        switch period.unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        }
      return period.value == 1 ? "a \(unit)" : "every \(period.value) \(unit)s"
    }

    /// Under the price on its option: "once", "a month".
    public static func unit(_ product: StoreProduct, _ prices: StorePrices) -> String {
      product == .legacy ? "once" : per(prices.period)
    }

    /// "Jan 15": the dates a subscription's rows and lines name.
    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
      let locale = calendar.locale.flatMap { $0.identifier.isEmpty ? nil : $0 } ?? .current
      let formatter = DateFormatter()
      formatter.locale = locale
      formatter.calendar = calendar
      formatter.timeZone = calendar.timeZone
      formatter.setLocalizedDateFormatFromTemplate("MMMd")
      return formatter.string(from: date)
    }

    // MARK: Settings (D163): what the person has.

    // MARK: Tonight (D163): Off once Monthly is over, and the billing note.

    /// A day before the grace runs out with no word from StoreKit (`SubscriptionNotice`).
    public static let noticeTitle = "Open \(Copy.name) to check your subscription"
    public static func noticeBody(day: String, time: String) -> String {
      "Apps stop locking from \(day) at \(time) until \(Copy.name) has checked it."
    }
  }
}
