import Foundation

/// Dusk's two ways to pay (D163): Legacy Edition, bought once, and Monthly, renewing until
/// cancelled. Their prices are set in App Store Connect only (D34); the app shows StoreKit's.
public enum StoreProduct: String, CaseIterable, Sendable, Hashable {
  /// Non-consumable: the one purchase from before D163, renamed. Its buyers keep it.
  case legacy = "com.advan.toll.full"
  /// Auto-renewable, one month, the only one in the subscription group "Dusk".
  case monthly = "com.advan.toll.monthly"
}

/// The monthly subscription as the app last heard it from StoreKit (D163). Kept in the state file
/// so the extensions, which never ask StoreKit, can tell whether a night may lock.
public struct Subscription: Codable, Hashable, Sendable {
  /// StoreKit's word for it, as `StoreReading` mapped it.
  public enum Status: String, Codable, Sendable, CaseIterable {
    /// Paid through `until`, renewing then or not.
    case active
    /// A renewal failed and Apple keeps access while it retries: `until` is that grace's end.
    case billingGrace
    /// A renewal failed and Apple has stopped access while it retries.
    case billingRetry
    /// Over: cancelled and run out, or not renewed.
    case expired
    /// Refunded, or revoked by Apple.
    case revoked

    /// Apple grants access while it holds, up to `until`.
    public var grantsAccess: Bool { self == .active || self == .billingGrace }
  }

  public var status: Status
  /// The end of the access StoreKit last vouched for: the period's end, or the billing grace's.
  public var until: Date
  /// It renews at `until`; false once cancelled, so it runs to `until` and ends.
  public var renews: Bool
  /// When Dusk found it no longer let nights lock, kept so a night begun before then runs to its
  /// end (D141). Nil while it lets them, and after a refund, which lifts a lock at once (D130).
  public var ended: Date?

  public init(status: Status, until: Date, renews: Bool = true, ended: Date? = nil) {
    self.status = status
    self.until = until
    self.renews = renews
    self.ended = ended
  }

  /// Whether it lets blocks on at `now`. Apple's access runs to `until`; past it, with no newer
  /// word from StoreKit, `subscription.checkGraceDays` more (D163): a renewal lands without Dusk
  /// opening and the extensions can't ask, so a paying subscriber is never switched off because
  /// Dusk's copy is old. After that grace it's off until the app hears from StoreKit again.
  public func entitles(at now: Date, config: TollConfig) -> Bool {
    status.grantsAccess && now < lapse(config)
  }

  /// When it stops letting nights lock by its own dates: the grace after `until` while Apple
  /// granted access, else `until`.
  public func lapse(_ config: TollConfig) -> Date {
    guard status.grantsAccess else { return until }
    return until.addingTimeInterval(TimeInterval(config.subscription.checkGraceDays * 86_400))
  }

  /// Apple will charge for it again: renewing, and on or retrying a failed renewal. Buying Legacy
  /// Edition doesn't stop that, so it's said before and after (D163).
  public var charges: Bool {
    renews && (status.grantsAccess || status == .billingRetry)
  }

  /// Not letting nights lock only because its date passed with no word from StoreKit since: the
  /// next check may find it renewed.
  public func unchecked(at now: Date, config: TollConfig) -> Bool {
    status.grantsAccess && !entitles(at: now, config: config)
  }

  /// Every reconcile, by trusted time, as `Trial.advance` keeps the free nights' end: the moment
  /// it was found over is kept, never later than now. One later than trusted now came from a clock
  /// set forward and is let go, to be found again if it holds.
  mutating func advance(now: Date, config: TollConfig) {
    if let ended, ended > now { self.ended = nil }
    if entitles(at: now, config: config) {
      ended = nil
    } else if ended == nil, status != .revoked {
      ended = min(lapse(config), now)
    }
  }
}

extension TrialState {
  /// Paid now: Legacy Edition, or Monthly letting nights lock (D163).
  public func paid(at now: Date, config: TollConfig) -> Bool {
    purchased || subscription?.entitles(at: now, config: config) == true
  }

  /// Monthly as Apple last granted it, whatever the date: the free nights stop counting their
  /// skips for a subscriber, as for a buyer.
  public var subscribed: Bool { subscription?.status.grantsAccess == true }

  /// When paid access or the free nights were last found over: a block begun before then runs to
  /// its end (D141).
  public var accessEnded: Date? {
    [ended, subscription?.ended].compactMap { $0 }.max()
  }
}
