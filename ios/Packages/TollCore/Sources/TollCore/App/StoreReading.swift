import Foundation

/// What StoreKit said about this Apple Account's purchases, as the StoreKit adapter read it
/// (D163). The adapter only reports; which of it Dusk keeps, and what that lets lock, is decided
/// here and tested.
public struct StoreReading: Sendable, Equatable {
  /// One verified transaction from `Transaction.currentEntitlements`. Unverified ones never
  /// reach here.
  public struct Entitlement: Sendable, Equatable {
    public var product: String
    public var expires: Date?
    /// `revocationDate` is set: refunded or revoked.
    public var revoked: Bool
    /// `isUpgraded`: replaced by another subscription in its group.
    public var upgraded: Bool

    public init(
      product: String, expires: Date? = nil, revoked: Bool = false, upgraded: Bool = false
    ) {
      self.product = product
      self.expires = expires
      self.revoked = revoked
      self.upgraded = upgraded
    }
  }

  /// `Product.SubscriptionInfo.RenewalState`, by name.
  public enum Renewal: Sendable, Equatable {
    case subscribed, inGracePeriod, inBillingRetry, expired, revoked
  }

  /// The subscription's latest status: its renewal state, the current transaction's end, and its
  /// renewal info.
  public struct Status: Sendable, Equatable {
    public var renewal: Renewal
    /// The latest transaction's `expirationDate`.
    public var expires: Date?
    /// `RenewalInfo.gracePeriodExpirationDate`: Apple keeps access until then while it retries.
    public var graceUntil: Date?
    /// `RenewalInfo.willAutoRenew`: false once cancelled.
    public var willRenew: Bool

    public init(renewal: Renewal, expires: Date?, graceUntil: Date? = nil, willRenew: Bool = true) {
      self.renewal = renewal
      self.expires = expires
      self.graceUntil = graceUntil
      self.willRenew = willRenew
    }
  }

  public enum Monthly: Sendable, Equatable {
    /// StoreKit holds no transaction for it on this Apple Account.
    case none
    case status(Status)
    /// Asking failed (offline, StoreKit's error, an answer that couldn't be verified).
    case unknown
  }

  public var entitlements: [Entitlement]
  public var monthly: Monthly

  public init(entitlements: [Entitlement] = [], monthly: Monthly = .none) {
    self.entitlements = entitlements
    self.monthly = monthly
  }

  /// A transaction just bought and verified, in case StoreKit's lists don't have it yet.
  public mutating func add(_ bought: Entitlement) {
    if !entitlements.contains(bought) { entitlements.append(bought) }
  }

  /// Legacy Edition: bought and not revoked. Refunded ones aren't current entitlements, or carry
  /// their revocation.
  public var legacy: Bool {
    entitlements.contains { $0.product == StoreProduct.legacy.rawValue && !$0.revoked }
  }

  /// The latest end a current Monthly transaction vouches for: not revoked, not upgraded away.
  /// Expired ones count by their date, so only one still to end lets anything lock.
  var current: Date? {
    entitlements.filter {
      $0.product == StoreProduct.monthly.rawValue && !$0.revoked && !$0.upgraded
    }
    .compactMap(\.expires).max()
  }

  /// What Dusk keeps of Monthly. A status from StoreKit is its word; a current transaction still
  /// to end is access whatever a stale status says, unless it was refunded. With nothing to go on
  /// (no answer, or no transaction where one was kept), what was kept stays, and its date and
  /// `subscription.checkGraceDays` bound it: StoreKit not answering never ends a subscription.
  public func subscription(previous: Subscription?, now: Date) -> Subscription? {
    let current = current.flatMap { $0 > now ? $0 : nil }
    switch monthly {
    case .status(let status):
      var kept = Self.kept(status, previous: previous)
      if let current, kept.status != .revoked {
        if !kept.status.grantsAccess { kept.status = .active }
        kept.until = max(kept.until, current)
      }
      return kept
    case .none, .unknown:
      guard let current else { return previous }
      return Subscription(
        status: .active, until: max(current, previous?.until ?? current),
        renews: previous?.renews ?? true)
    }
  }

  static func kept(_ status: Status, previous: Subscription?) -> Subscription {
    let until = status.expires ?? previous?.until ?? .distantPast
    switch status.renewal {
    case .subscribed:
      return Subscription(status: .active, until: until, renews: status.willRenew)
    case .inGracePeriod:
      return Subscription(
        status: .billingGrace, until: max(until, status.graceUntil ?? until),
        renews: status.willRenew)
    case .inBillingRetry:
      return Subscription(status: .billingRetry, until: until, renews: status.willRenew)
    case .expired:
      return Subscription(status: .expired, until: until, renews: false)
    case .revoked:
      return Subscription(status: .revoked, until: until, renews: false)
    }
  }

  /// Something to restore: Legacy Edition, or Monthly letting nights lock now, by this answer
  /// alone (a kept copy doesn't count as found).
  public func found(now: Date, config: TollConfig) -> Bool {
    legacy || subscription(previous: nil, now: now)?.entitles(at: now, config: config) == true
  }

  /// StoreKit's answer into the state (`Command.store`). The moment Dusk learns that what let
  /// nights lock has ended is when it ended for Dusk, so a night begun on the kept copy runs to
  /// its end (D141); a refund lifts it at once, as a refunded purchase does (D130).
  static func apply(
    _ reading: StoreReading, to trial: inout TrialState, now: Date, config: TollConfig
  ) {
    trial.purchased = reading.legacy
    let before = trial.subscription
    let was = before?.entitles(at: now, config: config) == true
    guard var next = reading.subscription(previous: before, now: now) else {
      trial.subscription = nil
      return
    }
    if next.entitles(at: now, config: config) || next.status == .revoked {
      next.ended = nil
    } else {
      next.ended = was ? now : before?.ended
    }
    trial.subscription = next
  }
}
