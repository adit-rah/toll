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
  /// The latest trusted time a reconcile has seen since StoreKit last gave a status (D163):
  /// setting the clock back can't make an old copy let nights lock again. A fresh status from
  /// StoreKit clears it, so a clock once set too far forward can't hold a subscriber off either.
  public var seen: Date?
  /// The boot `seen` was read in. Within a boot the anchored clock is trusted (D12); a later boot
  /// whose clock reads far earlier drops it, so a clock wrong at one start can't hold a
  /// subscriber off once it's put right. Setting the clock back across a restart can regain the
  /// time to the copy's lapse, as it can the last free night: only StoreKit knows the real date.
  public var seenBoot: String?
  /// The latest `signedDate` of a status the App Store gave: a status signed later is a fresh
  /// answer, and clears `seen` whatever its dates.
  public var signed: Date?

  public init(
    status: Status, until: Date, renews: Bool = true, ended: Date? = nil, seen: Date? = nil,
    seenBoot: String? = nil, signed: Date? = nil
  ) {
    self.signed = signed
    self.status = status
    self.until = until
    self.renews = renews
    self.ended = ended
    self.seen = seen
    self.seenBoot = seenBoot
  }

  /// Whether it lets blocks on at `now`, or at the latest time already seen if the clock reads
  /// earlier. Apple's access runs to `until`; past it, with no newer word from StoreKit and while
  /// it renews, `subscription.checkGraceDays` more (D163): a renewal lands without Dusk opening
  /// and the extensions can't ask, so a paying subscriber is never switched off because Dusk's
  /// copy is old. After that grace it's off until the app hears from StoreKit again.
  public func entitles(at now: Date, config: TollConfig) -> Bool {
    status.grantsAccess && max(now, seen ?? now) < lapse(config)
  }

  /// When it stops letting nights lock by its own dates: while Apple granted access and it
  /// renews, the grace after `until`; cancelled, or once Apple stopped access, `until` itself, since
  /// nothing will renew it.
  public func lapse(_ config: TollConfig) -> Date {
    guard status.grantsAccess, renews else { return until }
    return until.addingTimeInterval(TimeInterval(config.subscription.checkGraceDays * 86_400))
  }

  /// Apple will charge for it again: renewing, and on or retrying a failed renewal. Buying Legacy
  /// Edition doesn't stop that, so it's said before and after (D163).
  public var charges: Bool {
    renews && (status.grantsAccess || status == .billingRetry)
  }

  /// Not letting nights lock only because its renewal date passed with no word from StoreKit
  /// since: the next check may find it renewed. A cancelled one simply ended.
  public func unchecked(at now: Date, config: TollConfig) -> Bool {
    status.grantsAccess && renews && !entitles(at: now, config: config)
  }

  /// Every reconcile, by trusted time, as `Trial.advance` keeps the free nights' end: the latest
  /// time seen, and the moment it was found over, never later than now. One later than trusted now
  /// (the app's wall clock a moment ahead of the anchored time, or a clock set forward) is brought
  /// back to now, never dropped: dropped, it would be found again at `until`, before a night that
  /// began on the kept copy, and lift it part way (D141).
  mutating func advance(now: Date, boot: String? = nil, config: TollConfig) {
    let tolerance = TimeInterval(config.clock.jumpMinutes * 60)
    if let seen, let boot, let seenBoot, boot != seenBoot, now < seen - tolerance {
      self.seen = nil
    }
    if seen.map({ now >= $0 }) ?? true {
      seen = now
      seenBoot = boot ?? seenBoot
    }
    if let ended, ended > now { self.ended = now }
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
