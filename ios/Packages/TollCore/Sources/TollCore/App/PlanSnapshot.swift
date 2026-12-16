import Foundation

/// Settings' rows about paying (D163): what the person has, Manage subscription while Apple may
/// charge for Monthly, the way to the choice by day (`Selling`), and Restore.
public struct PlanSnapshot: Equatable, Sendable {
  public enum Have: Equatable, Sendable {
    /// Nothing paid for: the free nights' row, running or used.
    case freeNights
    case legacy
    case monthly
  }

  public var have: Have
  /// Legacy Edition's or Monthly's row; nil for the free nights, which have their own.
  public var title: String?
  public var detail: String?
  /// The row's link to the choice: nothing paid for (the free nights, Off, Monthly over), while a
  /// price may show.
  public var offers: Bool
  /// Manage subscription (`AppStore.showManageSubscriptions`): while Apple may still charge for
  /// Monthly, or it's on.
  public var manage: Bool
  /// Under Manage subscription beside Legacy Edition: Monthly still renews (D163).
  public var manageDetail: String?
  /// A subscriber's way to Legacy Edition, its price as the detail, while a price may show.
  public var legacy: String?
  /// Restore stays until Legacy Edition is found; a subscriber may still have it elsewhere.
  public var restore: Bool

  public init(
    state: DuskState, prices: StorePrices, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) {
    let trial = state.trial
    let monthly = trial.subscription
    let sells = Selling.allowed(state, now: now, calendar: calendar)
    let day = { (date: Date) in Copy.Plans.day(date, calendar: calendar) }
    restore = !trial.purchased
    manage = monthly.map { $0.charges || $0.status.grantsAccess } == true
    manageDetail = nil
    legacy = nil
    if trial.purchased {
      have = .legacy
      title = Copy.Plans.legacy
      detail = Copy.Plans.legacyDetail
      offers = false
      if let monthly, monthly.charges {
        manageDetail = Copy.Plans.stillRenews(monthly.until > now ? day(monthly.until) : nil)
      }
      return
    }
    guard let monthly else {
      have = .freeNights
      offers = sells && !trial.paid(at: now, config: config)
      return
    }
    have = .monthly
    title = Copy.Plans.monthly
    detail = Self.detail(monthly, now: now, config: config, day: day)
    let paid = trial.paid(at: now, config: config)
    offers = sells && !paid && monthly.status != .billingRetry
    if sells, !offers, monthly.charges || paid {
      legacy = Copy.Plans.price(.legacy, prices)
    }
  }

  /// Monthly's row: when it renews or ends, or what's wrong.
  static func detail(
    _ monthly: Subscription, now: Date, config: TollConfig, day: (Date) -> String
  ) -> String {
    switch monthly.status {
    case .active, .billingGrace:
      if now >= monthly.until {
        return monthly.renews
          ? Copy.Plans.notChecked(day(monthly.until)) : Copy.Plans.endedOn(day(monthly.until))
      }
      if monthly.status == .billingGrace { return Copy.Plans.billingRowUntil(day(monthly.until)) }
      return monthly.renews
        ? Copy.Plans.renews(day(monthly.until)) : Copy.Plans.ends(day(monthly.until))
    case .billingRetry: return Copy.Plans.billingRow
    case .expired, .revoked: return Copy.Plans.endedOn(day(monthly.until))
    }
  }
}
