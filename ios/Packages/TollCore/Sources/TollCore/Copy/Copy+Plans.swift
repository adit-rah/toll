import Foundation

extension Copy {
  /// Dusk's two ways to pay (D163), by the names App Store Connect gives them. Every price is
  /// StoreKit's (`StorePrices`), never written here; until it answers, words stand in its place.
  public enum Plans {
    public static let legacy = "Legacy Edition"
    public static let monthly = "Monthly"

    public static func title(_ product: StoreProduct) -> String {
      product == .legacy ? legacy : monthly
    }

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

    /// "$24.99 once" and "$4.99 a month", or what each is until StoreKit answers.
    public static func price(_ product: StoreProduct, _ prices: StorePrices) -> String {
      switch product {
      case .legacy: prices.legacy.map { "\($0) once" } ?? "One purchase"
      case .monthly:
        prices.monthly.map { "\($0) \(per(prices.period))" } ?? capitalized(renewing(prices))
      }
    }

    /// Under the price on its option: "once", "a month".
    public static func unit(_ product: StoreProduct, _ prices: StorePrices) -> String {
      product == .legacy ? "once" : per(prices.period)
    }

    /// "each month", "every 3 months".
    static func each(_ period: StorePrices.Period?) -> String {
      let period = period ?? .month
      return period.value == 1 ? "each \(per(period).dropFirst(2))" : per(period)
    }

    /// What each keeps, under its name.
    public static func detail(_ product: StoreProduct) -> String {
      product == .legacy ? legacyDetail : "Renews until you cancel"
    }

    /// "renews each month", by StoreKit's period.
    static func renewing(_ prices: StorePrices) -> String {
      let period = prices.period ?? .month
      return period.value == 1
        ? "renews each \(per(period).dropFirst(2))" : "renews \(per(period))"
    }

    /// Both, as one line: "$24.99 once, or $4.99 a month". Before StoreKit answers, the kinds.
    public static func both(_ prices: StorePrices) -> String {
      guard let legacy = prices.legacy, let monthly = prices.monthly else {
        return "One purchase, or monthly"
      }
      return "\(legacy) once, or \(monthly) \(per(prices.period))"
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

    public static let manage = "Manage subscription"
    public static let checkAgain = "Check again"

    // MARK: Settings (D163): what the person has.

    public static let legacyDetail = "One payment, no renewal"
    public static func renews(_ day: String) -> String { "Renews \(day)" }
    public static func ends(_ day: String) -> String { "Ends \(day)" }
    public static func endedOn(_ day: String) -> String { "Ended \(day)" }
    public static let billingRow = "Apple couldn't renew it"
    public static func billingRowUntil(_ day: String) -> String {
      "Apple couldn't renew it; on until \(day)"
    }
    public static func notChecked(_ day: String) -> String { "Not checked since \(day)" }
    /// Under Manage subscription, beside Legacy Edition: paying twice is never a surprise.
    public static func stillRenews(_ day: String?) -> String {
      day.map { "Monthly still renews \($0)" } ?? "Monthly still renews"
    }
    public static func restored(_ product: StoreProduct) -> String {
      product == .legacy ? Settings.restored : "Monthly restored."
    }

    // MARK: Tonight (D163): Off once Monthly is over, and the billing note.

    public static let offEnded = "Your Monthly subscription ended."
    public static let offEndedToday = "Your Monthly subscription ended this morning."
    public static let billingOff = "Apple couldn't renew your Monthly subscription."
    /// Off because its date passed a week ago with no word from StoreKit since (D163).
    public static func unchecked(since day: String) -> String {
      "\(name) hasn't been able to check your subscription since \(day)."
    }
    /// A day before the grace runs out with no word from StoreKit (`SubscriptionNotice`).
    public static let noticeTitle = "Open \(Copy.name) to check your subscription"
    public static func noticeBody(day: String, time: String) -> String {
      "Apps stop locking from \(day) at \(time) until \(Copy.name) has checked it."
    }
    /// In Apple's billing grace: on, and until when.
    public static func billingCard(until day: String) -> String {
      "Apple couldn't renew your subscription; \(name) stays on until \(day)."
    }
  }
}
