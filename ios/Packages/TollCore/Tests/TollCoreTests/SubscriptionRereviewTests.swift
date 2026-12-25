import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D163's second review: a stale status just after buying, an empty lookup that isn't an answer,
/// the time seen across restarts and from old statuses, and the notice by day.
struct SubscriptionRereviewTests {
  let config = TollConfig.defaults
  let monthlyID = StoreProduct.monthly.rawValue

  func subscriber(_ subscription: Subscription?) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 1, 12)
    s.trial.start = date(2026, 11, 1, 12)
    s.trial.subscription = subscription
    return s
  }

  /// Monthly ended Nov 20, bought again Dec 15: the status read straight after still says
  /// expired, but the transaction just bought ends later, both dates the App Store's, so it holds.
  @Test func aPurchaseBeatsAStatusThatHasntCaughtUp() {
    var s = subscriber(
      Subscription(status: .expired, until: date(2026, 11, 20, 9), renews: false))
    let now = date(2026, 12, 15, 15)
    var reading = StoreReading(
      monthly: .status(.init(renewal: .expired, expires: date(2026, 11, 20, 9), willRenew: false)))
    reading.add(.init(product: monthlyID, expires: date(2027, 1, 15, 15)))
    #expect(apply(.store(reading), &s, now) == nil)
    run(&s, now.addingTimeInterval(1))
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.status == .active)
    #expect(s.trial.subscription?.until == date(2027, 1, 15, 15))
    #expect(s.trial.subscription?.renews == true)
    // An older transaction than the status changes nothing.
    let older = StoreReading(
      entitlements: [.init(product: monthlyID, expires: date(2026, 10, 20, 9))],
      monthly: .status(.init(renewal: .expired, expires: date(2026, 11, 20, 9))))
    #expect(older.subscription(previous: nil, now: now)?.status == .expired)
  }

  /// `.unknown` keeps a paying subscriber; only `.none`, the App Store saying this Apple Account
  /// never subscribed, ends the copy. The adapter maps an empty lookup to `.unknown`.
  @Test func onlyAnAnswerEndsTheCopy() {
    let kept = Subscription(status: .active, until: date(2026, 12, 20, 15))
    let now = date(2026, 12, 15, 15)
    let hiccup = StoreReading(monthly: .unknown).subscription(previous: kept, now: now)
    #expect(hiccup == kept)
    #expect(hiccup?.entitles(at: now, config: config) == true)
    let never = StoreReading(monthly: .none).subscription(previous: kept, now: now)
    #expect(never?.status == .expired)
  }

  /// Started with the clock at Feb 1, then put right to Dec 15 and restarted: a subscriber paid
  /// through Jan 10 locks again. Within one start, setting the clock back changes nothing.
  @Test func aWrongClockAtOneStartDoesntHoldASubscriberOff() {
    var s = subscriber(Subscription(status: .active, until: date(2027, 1, 10, 15)))
    let wrong = date(2027, 2, 1, 15)
    run(&s, wrong, monotonic: boot(wrong, id: "one"))
    #expect(!s.trial.entitled)
    let right = date(2026, 12, 15, 15)
    run(&s, right, monotonic: boot(right, id: "two"))
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.seenBoot == "two")
  }

  @Test func setBackWithinOneStartKeepsTheTimeSeen() {
    var s = subscriber(Subscription(status: .active, until: date(2026, 12, 1, 15)))
    let late = date(2026, 12, 12, 15)
    run(&s, late, monotonic: boot(late, id: "one"))
    let back = date(2026, 12, 3, 15)
    run(&s, back, monotonic: boot(back, shift: 0, id: "one"))
    #expect(!s.trial.entitled)
  }

  /// A cached old `.subscribed` status (offline, the clock set back) can't revive a lapsed copy;
  /// a status that ends later than the time seen can.
  @Test func onlyALaterStatusClearsTheTimeSeen() {
    let seen = date(2026, 12, 12, 15)
    let lapsed = Subscription(
      status: .active, until: date(2026, 12, 1, 15), seen: seen, seenBoot: "one")
    let now = date(2026, 12, 3, 15)
    let old = StoreReading(
      monthly: .status(.init(renewal: .subscribed, expires: date(2026, 12, 1, 15))))
    let kept = old.subscription(previous: lapsed, now: now)
    #expect(kept?.seen == seen)
    #expect(kept?.entitles(at: now, config: config) == false)
    let renewed = StoreReading(
      monthly: .status(.init(renewal: .subscribed, expires: date(2027, 1, 1, 15))))
    let fresh = renewed.subscription(previous: lapsed, now: now)
    #expect(fresh?.seen == nil)
    #expect(fresh?.entitles(at: now, config: config) == true)
  }

  /// The notice comes by day, at `subscription.noticeHour` the day before the lapse, and never
  /// inside the night's hours: a night slept in the day moves it to the night's end.
  @Test func theNoticeComesByDay() throws {
    let lapse = date(2026, 12, 17, 2)
    var s = subscriber(Subscription(status: .active, until: date(2026, 12, 10, 2)))
    let at = try #require(
      SubscriptionNotice.time(before: lapse, state: s, calendar: london, config: config))
    #expect(at == date(2026, 12, 16, 12))
    // Sleep from 9 am to 5 pm: noon is inside it, so the notice comes at its end, 5 pm and its
    // buffer after, still before the lapse.
    s.blocks = [sleepBlock(TimeWindow(start: time(9), end: time(17)))]
    let moved = try #require(
      SubscriptionNotice.time(before: lapse, state: s, calendar: london, config: config))
    #expect(s.lockSleep?.schedule.occurrence(containing: moved, calendar: london) == nil)
    #expect(moved < lapse)
    #expect(moved > date(2026, 12, 16, 12))
  }
}

/// D163's third review: a refund stays final, and a status the App Store signed later clears a
/// time seen by a clock that was wrong.
struct SubscriptionSignedTests {
  let config = TollConfig.defaults
  let monthlyID = StoreProduct.monthly.rawValue

  /// A refund with no date and a transaction still listed: the refund holds.
  @Test func aRefundStaysFinal() {
    let reading = StoreReading(
      entitlements: [.init(product: monthlyID, expires: date(2027, 1, 15, 9))],
      monthly: .status(.init(renewal: .revoked, expires: nil)))
    #expect(
      reading.subscription(previous: nil, now: date(2026, 12, 15, 9))?.status == .revoked)
    let noDate = StoreReading(
      entitlements: [.init(product: monthlyID, expires: date(2027, 1, 15, 9))],
      monthly: .status(.init(renewal: .expired, expires: nil)))
    #expect(noDate.subscription(previous: nil, now: date(2026, 12, 15, 9))?.status == .expired)
  }

  /// The clock read Feb 1 at a start and was put right to Dec 15 in the same start: the time seen
  /// stays, but a status the App Store signed later clears it, so Check again turns Dusk back on.
  @Test func aFreshlySignedStatusClearsAWrongTimeSeen() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 1, 12)
    s.trial.start = date(2026, 11, 1, 12)
    s.trial.subscription = Subscription(
      status: .active, until: date(2027, 1, 10, 15), signed: date(2026, 12, 10, 15))
    let wrong = date(2027, 2, 1, 15)
    run(&s, wrong, monotonic: boot(wrong, id: "one"))
    let right = date(2026, 12, 15, 15)
    let later = boot(wrong.addingTimeInterval(60), id: "one")
    run(&s, right, monotonic: later)
    #expect(!s.trial.entitled, "the same start keeps the time seen")
    // A cached status, signed no later than the one kept, changes nothing.
    let cached = Command.store(
      StoreReading(
        monthly: .status(
          .init(
            renewal: .subscribed, expires: date(2027, 1, 10, 15), signed: date(2026, 12, 10, 15)))))
    #expect(apply(cached, &s, right) == nil)
    run(&s, right, monotonic: later)
    #expect(!s.trial.entitled)
    // Check again: a fresh answer, signed now.
    let fresh = Command.store(
      StoreReading(
        monthly: .status(
          .init(renewal: .subscribed, expires: date(2027, 1, 10, 15), signed: right))))
    #expect(apply(fresh, &s, right) == nil)
    run(&s, right, monotonic: later)
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.signed == right)
  }
}
