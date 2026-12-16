import Foundation
import Testing

@testable import TollCore

/// D163: being entitled. Legacy Edition bought and not revoked, or Monthly active, in Apple's
/// billing grace, or kept within the grace after its date. Revoked, refunded, upgraded-away and
/// expired transactions don't count. StoreKit's adapter only reports; these rules decide.
struct SubscriptionTests {
  let now = date(2026, 12, 15, 15)
  let config = TollConfig.defaults
  let legacyID = StoreProduct.legacy.rawValue
  let monthlyID = StoreProduct.monthly.rawValue

  func reading(_ entitlements: [StoreReading.Entitlement] = [], _ monthly: StoreReading.Monthly)
    -> StoreReading
  {
    StoreReading(entitlements: entitlements, monthly: monthly)
  }

  func status(
    _ renewal: StoreReading.Renewal, expires: Date?, grace: Date? = nil, renew: Bool = true
  )
    -> StoreReading.Monthly
  {
    .status(.init(renewal: renewal, expires: expires, graceUntil: grace, willRenew: renew))
  }

  @Test func theProductsAreAppStoreConnects() {
    #expect(StoreProduct.legacy.rawValue == "com.advan.toll.full", "TestFlight buyers keep it")
    #expect(StoreProduct.monthly.rawValue == "com.advan.toll.monthly")
  }

  @Test func legacyEditionCountsUnlessRevoked() {
    #expect(reading([.init(product: legacyID)], .none).legacy)
    #expect(!reading([.init(product: legacyID, revoked: true)], .none).legacy)
    #expect(!reading([.init(product: monthlyID, expires: now + 86_400)], .none).legacy)
  }

  /// Each of StoreKit's renewal states, as Dusk keeps it.
  @Test func eachRenewalStateIsKept() throws {
    let end = date(2027, 1, 15, 9)
    let grace = date(2027, 1, 31, 9)
    let cases: [(StoreReading.Monthly, Subscription.Status, Date, Bool)] = [
      (status(.subscribed, expires: end), .active, end, true),
      (status(.inGracePeriod, expires: now - 3600, grace: grace), .billingGrace, grace, true),
      (status(.inBillingRetry, expires: now - 3600), .billingRetry, now - 3600, false),
      (status(.expired, expires: now - 3600), .expired, now - 3600, false),
      (status(.revoked, expires: end), .revoked, end, false),
    ]
    for (monthly, kept, until, entitles) in cases {
      let sub = try #require(reading(monthly: monthly).subscription(previous: nil, now: now))
      #expect(sub.status == kept)
      #expect(sub.until == until)
      #expect(sub.entitles(at: now, config: config) == entitles, "\(kept)")
    }
  }

  func reading(monthly: StoreReading.Monthly) -> StoreReading { reading([], monthly) }

  /// With a status, it's StoreKit's word: a current transaction only carries an active one's date
  /// further, since telling it's current reads the phone's clock. Without a status, a current
  /// transaction is access; upgraded-away, revoked and ended ones aren't.
  @Test func aStatusIsStoreKitsWord() throws {
    let end = date(2027, 1, 15, 9)
    let later = date(2027, 2, 15, 9)
    let expired = reading([.init(product: monthlyID, expires: end)], status(.expired, expires: end))
    #expect(expired.subscription(previous: nil, now: now)?.status == .expired)
    let carried = try #require(
      reading([.init(product: monthlyID, expires: later)], status(.subscribed, expires: end))
        .subscription(previous: nil, now: now))
    #expect(carried.until == later)
    let noStatus = try #require(
      reading([.init(product: monthlyID, expires: end)], .unknown).subscription(
        previous: nil, now: now))
    #expect(noStatus.status == .active)
    for gone in [
      StoreReading.Entitlement(product: monthlyID, expires: end, upgraded: true),
      .init(product: monthlyID, expires: end, revoked: true),
      .init(product: monthlyID, expires: now - 60),
    ] {
      #expect(reading([gone], .unknown).subscription(previous: nil, now: now) == nil, "\(gone)")
    }
    // A refund wins over the transaction it refunds.
    let refunded = reading(
      [.init(product: monthlyID, expires: end)], status(.revoked, expires: end))
    #expect(refunded.subscription(previous: nil, now: now)?.status == .revoked)
  }

  /// No answer is nothing to go on: what was kept stays, and its own date bounds it. StoreKit not
  /// answering never ends a subscription. No transaction at all on this Apple Account is an
  /// answer: what was kept has ended, so Off says so rather than that Dusk couldn't check.
  @Test func noAnswerKeepsWhatWasKeptButNoneIsAnAnswer() {
    let kept = Subscription(status: .active, until: date(2027, 1, 15, 9), seen: now)
    #expect(reading(monthly: .unknown).subscription(previous: kept, now: now) == kept)
    let gone = reading(monthly: .none).subscription(previous: kept, now: now)
    #expect(gone?.status == .expired)
    #expect(gone?.renews == false)
    #expect(gone?.until == kept.until)
    #expect(reading(monthly: .none).subscription(previous: nil, now: now) == nil)
    #expect(reading(monthly: .unknown).subscription(previous: nil, now: now) == nil)
    // A transaction the lists hold still counts with no status, and keeps the time seen.
    let fresh = reading([.init(product: monthlyID, expires: date(2027, 2, 15, 9))], .unknown)
    let carried = fresh.subscription(previous: kept, now: now)
    #expect(carried?.until == date(2027, 2, 15, 9))
    #expect(carried?.seen == now)
    // A fresh status clears it.
    #expect(
      reading(monthly: status(.subscribed, expires: date(2027, 2, 15, 9)))
        .subscription(previous: kept, now: now)?.seen == nil)
  }

  /// Legacy Edition is lowered only by a refund StoreKit reports: empty lists are no answer (N1).
  @Test func onlyARefundLowersLegacyEdition() {
    var s = setUp()
    s.trial.purchased = true
    #expect(apply(.store(StoreReading()), &s, now) == nil)
    #expect(s.trial.purchased, "empty lists keep a buyer")
    #expect(apply(.store(reading(monthly: .unknown)), &s, now) == nil)
    #expect(s.trial.purchased)
    #expect(apply(.store(StoreReading(refunded: [legacyID])), &s, now) == nil)
    #expect(!s.trial.purchased, "refunded")
    #expect(apply(boughtLegacy, &s, now) == nil)
    #expect(s.trial.purchased, "bought again")
  }

  @Test func paidIsLegacyOrMonthlyNow() {
    var trial = TrialState()
    #expect(!trial.paid(at: now, config: config))
    trial.purchased = true
    #expect(trial.paid(at: now, config: config))
    trial.purchased = false
    trial.subscription = Subscription(status: .active, until: now + 86_400)
    #expect(trial.paid(at: now, config: config))
    #expect(trial.subscribed)
    trial.subscription?.status = .billingRetry
    #expect(!trial.paid(at: now, config: config))
    #expect(!trial.subscribed)
  }

  /// The command keeps both: Legacy Edition in `purchased`, as before, Monthly beside it.
  @Test func theStoreCommandKeepsBoth() {
    var s = setUp()
    s.trial.start = date(2026, 11, 1, 12)
    let both = reading(
      [.init(product: legacyID), .init(product: monthlyID, expires: date(2027, 1, 15, 9))],
      status(.subscribed, expires: date(2027, 1, 15, 9)))
    #expect(apply(.store(both), &s, now) == nil)
    #expect(s.trial.purchased)
    #expect(s.trial.subscription?.status == .active)
    run(&s, now)
    #expect(s.trial.entitled)
    // Monthly refunded leaves Legacy Edition.
    #expect(
      apply(.store(reading([.init(product: legacyID)], status(.revoked, expires: nil))), &s, now)
        == nil)
    run(&s, now)
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.status == .revoked)
  }

  /// Found on a restore: what StoreKit holds now, never the copy kept from before.
  @Test func aRestoreFindsOnlyWhatStoreKitHolds() {
    #expect(reading([.init(product: legacyID)], .none).found(now: now, config: config))
    #expect(
      reading(monthly: status(.subscribed, expires: now + 86_400)).found(now: now, config: config))
    #expect(
      reading(monthly: status(.inGracePeriod, expires: now - 60, grace: now + 86_400)).found(
        now: now, config: config))
    #expect(!reading(monthly: status(.expired, expires: now - 60)).found(now: now, config: config))
    #expect(!reading(monthly: .unknown).found(now: now, config: config))
  }

  /// A status from a newer build reads as Apple's word that it's paid through its date; one with
  /// no readable date is dropped alone.
  @Test func aSubscriptionReadsLossily() throws {
    let unknown = Data(#"{"status":"paused","until":"2027-01-15T09:00:00Z","renews":true}"#.utf8)
    let read = try DuskStore.decoder.decode(Subscription.self, from: unknown)
    #expect(read.status == .active)
    #expect(read.until == date(2027, 1, 15, 9))
    let trial = Data(#"{"purchased":false,"subscription":{"status":"active"}}"#.utf8)
    #expect(try DuskStore.decoder.decode(TrialState.self, from: trial).subscription == nil)
  }

  /// A build before D163 would drop Monthly and switch a subscriber off: 15 while one is kept.
  @Test func theReaderGuardsAKeptSubscription() {
    var s = setUp()
    #expect(s.reader < 15)
    s.trial.subscription = Subscription(status: .expired, until: now)
    #expect(s.reader == 15)
  }
}
