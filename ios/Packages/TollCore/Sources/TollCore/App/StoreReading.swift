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
    /// When the App Store signed this answer: the later of the renewal info's and the
    /// transaction's `signedDate`. A newer one is a fresh answer, not a cached copy.
    public var signed: Date?

    public init(
      renewal: Renewal, expires: Date?, graceUntil: Date? = nil, willRenew: Bool = true,
      signed: Date? = nil
    ) {
      self.renewal = renewal
      self.expires = expires
      self.graceUntil = graceUntil
      self.willRenew = willRenew
      self.signed = signed
    }
  }

  public enum Monthly: Sendable, Equatable {
    /// The App Store answered that this Apple Account never subscribed (an empty list from
    /// `Product.SubscriptionInfo.status(for:)`). A missing local transaction alone is `.unknown`.
    case none
    case status(Status)
    /// Asking failed (offline, StoreKit's error, an answer that couldn't be verified).
    case unknown
  }

  public var entitlements: [Entitlement]
  public var monthly: Monthly
  /// Products whose latest transaction StoreKit reports refunded or revoked
  /// (`Transaction.latest(for:)` with a `revocationDate`). Only this lowers Legacy Edition: an
  /// empty list of entitlements is no answer.
  public var refunded: Set<String>

  public init(
    entitlements: [Entitlement] = [], monthly: Monthly = .none, refunded: Set<String> = []
  ) {
    self.entitlements = entitlements
    self.monthly = monthly
    self.refunded = refunded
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

  /// Legacy Edition as Dusk keeps it: found now, or kept from before unless StoreKit says it was
  /// refunded. StoreKit's lists coming back empty (not synced yet, another moment's hiccup) never
  /// switches off a buyer.
  public func keepsLegacy(_ before: Bool) -> Bool {
    legacy || (before && !refunded.contains(StoreProduct.legacy.rawValue))
  }

  /// The latest end a verified Monthly transaction vouches for: not revoked, not upgraded away.
  /// Both it and a status's expiry are App Store-signed dates, so comparing them reads no clock.
  var latest: Date? {
    entitlements.filter {
      $0.product == StoreProduct.monthly.rawValue && !$0.revoked && !$0.upgraded
    }
    .compactMap(\.expires).max()
  }

  /// What Dusk keeps of Monthly.
  /// - A status is StoreKit's word, unless a verified transaction ends later than the status's own
  ///   expiry: then the status is stale (as just after buying, before it catches up) and the
  ///   transaction's date holds. The transaction just bought is in the list (`add`), so a purchase
  ///   always counts.
  /// - `.none` is the App Store saying this Apple Account never subscribed: what was kept has
  ///   ended. The adapter says it only on that answer, never because a lookup came back empty.
  /// - With no answer, what was kept stays, a transaction still to end carrying it on, and its date
  ///   and `subscription.checkGraceDays` bound it: StoreKit not answering never ends a
  ///   subscription.
  /// - A refund, and the App Store's "never subscribed", are final: no transaction overrides them.
  /// - The time seen goes when the new date runs past it, or when the App Store signed the status
  ///   later than any kept before: an old cached status can't revive a lapsed copy after the clock
  ///   was set back, and a fresh one clears a time seen by a clock that was wrong.
  public func subscription(previous: Subscription?, now: Date) -> Subscription? {
    var next: Subscription?
    switch monthly {
    case .status(let status):
      var kept = Self.kept(status, previous: previous)
      if status.renewal != .revoked, let expires = status.expires, let latest, latest > expires {
        if !kept.status.grantsAccess { kept.renews = true }
        kept.status = .active
        kept.until = latest
      }
      next = kept
    case .none:
      guard var ended = previous else { return nil }
      ended.status = .expired
      ended.renews = false
      next = ended
    case .unknown:
      guard let latest, latest > now else { return previous }
      var kept = previous ?? Subscription(status: .active, until: latest)
      if !kept.status.grantsAccess { kept.status = .active }
      kept.until = max(kept.until, latest)
      next = kept
    }
    guard var next else { return nil }
    next.seen = previous?.seen
    next.seenBoot = previous?.seenBoot
    next.signed = previous?.signed
    if case .status(let status) = monthly {
      let fresher = status.signed.map { signed in previous?.signed.map { signed > $0 } ?? true }
      if fresher == true || next.seen.map({ next.until > $0 }) == true {
        next.seen = nil
        next.seenBoot = nil
      }
      next.signed = [previous?.signed, status.signed].compactMap { $0 }.max()
    }
    return next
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
    trial.purchased = reading.keepsLegacy(trial.purchased)
    let before = trial.subscription
    guard var next = reading.subscription(previous: before, now: now) else {
      trial.subscription = nil
      return
    }
    if next.entitles(at: now, config: config) || next.status == .revoked {
      next.ended = nil
    } else {
      next.ended = Self.ended(before: before, now: now, config: config)
    }
    trial.subscription = next
  }

  /// When what Dusk went by stopped letting nights lock: now, if it still did; otherwise the end
  /// already kept, or the kept copy's own lapse. Never earlier than the copy would have ended by
  /// itself, so a night begun on it runs to its end (D141).
  static func ended(before: Subscription?, now: Date, config: TollConfig) -> Date? {
    guard let before else { return nil }
    if before.entitles(at: now, config: config) { return now }
    if let ended = before.ended { return ended }
    return before.status.grantsAccess ? min(before.lapse(config), now) : nil
  }
}
