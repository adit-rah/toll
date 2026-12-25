import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D163: a paying subscriber is never switched off because Dusk's copy is old. Past the date
/// StoreKit last gave, Monthly keeps nights locking for `subscription.checkGraceDays` while Dusk
/// can't check; then it's Off, and the next answer that it renewed turns it straight back on. A
/// night that has begun is never lifted part way (D141), except by a refund.
struct SubscriptionLapseTests {
  let sleep = BlockID("sleep")
  let config = TollConfig.defaults

  /// Set up in November, the free nights long over, Monthly paid through `until`.
  func subscriber(until: Date, status: Subscription.Status = .active) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 1, 12)
    s.trial.start = date(2026, 11, 1, 12)
    s.trial.subscription = Subscription(status: status, until: until)
    return s
  }

  func store(_ renewal: StoreReading.Renewal, expires: Date, grace: Date? = nil) -> Command {
    .store(
      StoreReading(
        monthly: .status(.init(renewal: renewal, expires: expires, graceUntil: grace))))
  }

  @Test func theGraceIsAWeekAndATunable() {
    #expect(config.subscription.checkGraceDays == 7)
    let sub = Subscription(status: .active, until: date(2026, 12, 10, 15))
    #expect(sub.lapse(config) == date(2026, 12, 17, 15))
  }

  /// Unopened past its date, nights keep locking through the grace, then Dusk is Off and says it
  /// couldn't check; nothing is scheduled while it's off (D130).
  @Test func pastItsDateNightsLockThroughTheGraceThenStop() {
    let until = date(2026, 12, 10, 15)
    var s = subscriber(until: until)
    run(&s, date(2026, 12, 12, 23), .windowStart)
    #expect(s.trial.entitled)
    #expect(s.runtime.active[sleep] != nil, "two days past its date, the night locks")
    run(&s, date(2026, 12, 13, 7, 30), .windowEnd)
    run(&s, date(2026, 12, 17, 14), .launch)
    #expect(s.trial.entitled)
    let off = run(&s, date(2026, 12, 17, 23), .windowStart)
    #expect(!s.trial.entitled)
    #expect(s.runtime.active.isEmpty)
    #expect(off.windows == [], "Off runs nothing")
    #expect(s.trial.subscription?.ended == date(2026, 12, 17, 15))
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 12, 18, 9), calendar: london)
    #expect(home.hero == .off(.unchecked(since: until)))
  }

  /// Opening Dusk checks: renewed, it's straight back on, schedules and all.
  @Test func aRenewalFoundTurnsItStraightBackOn() {
    var s = subscriber(until: date(2026, 12, 1, 15))
    run(&s, date(2026, 12, 12, 15))
    #expect(!s.trial.entitled)
    #expect(
      apply(store(.subscribed, expires: date(2027, 1, 1, 15)), &s, date(2026, 12, 12, 15)) == nil)
    let back = run(&s, date(2026, 12, 12, 15, 1))
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.ended == nil)
    #expect(back.windows?.isEmpty == false)
  }

  /// The grace ends in the night: the night it began runs to its end, and the next doesn't lock.
  @Test func aNightBegunBeforeTheLapseRunsToItsEnd() {
    var s = subscriber(until: date(2026, 12, 10, 2))
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(s.runtime.active[sleep] != nil)
    run(&s, date(2026, 12, 17, 3), .doorLocked)
    #expect(!s.trial.entitled)
    #expect(s.runtime.active[sleep] != nil, "never lifted part way (D141)")
    run(&s, date(2026, 12, 17, 7, 5), .windowEnd)
    #expect(s.runtime.active.isEmpty)
    run(&s, date(2026, 12, 17, 23), .windowStart)
    #expect(s.runtime.active.isEmpty)
  }

  /// Learning mid-night that it ended days ago: the night that began on the kept copy runs on.
  @Test func learningItEndedMidNightLetsTheNightFinish() {
    let until = date(2026, 12, 12, 15)
    var s = subscriber(until: until)
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(apply(store(.expired, expires: until), &s, date(2026, 12, 17, 1)) == nil)
    #expect(s.trial.subscription?.ended == date(2026, 12, 17, 1))
    run(&s, date(2026, 12, 17, 1, 1), .entitlement)
    #expect(!s.trial.entitled)
    #expect(s.runtime.active[sleep] != nil)
    run(&s, date(2026, 12, 17, 23), .windowStart)
    #expect(s.runtime.active.isEmpty)
  }

  /// A refund lifts a lock at once, as a refunded purchase does (D130).
  @Test func aRefundLiftsTheLockAtOnce() {
    var s = subscriber(until: date(2027, 1, 10, 15))
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(s.runtime.active[sleep] != nil)
    #expect(
      apply(store(.revoked, expires: date(2027, 1, 10, 15)), &s, date(2026, 12, 17, 1)) == nil)
    run(&s, date(2026, 12, 17, 1, 1), .entitlement)
    #expect(s.runtime.active.isEmpty)
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 12, 17, 9), calendar: london)
    #expect(home.hero == .off(.monthly(today: false)))
  }

  /// Billing retry: Apple has stopped access, so Dusk is Off and says why, with Manage
  /// subscription; in Apple's billing grace it stays on, and the band says so by day.
  @Test func billingProblemsAreSaid() {
    let grace = date(2026, 12, 20, 15)
    var s = subscriber(until: date(2026, 12, 10, 15))
    #expect(
      apply(
        store(.inGracePeriod, expires: date(2026, 12, 10, 15), grace: grace), &s,
        date(2026, 12, 12, 15)) == nil)
    run(&s, date(2026, 12, 12, 15))
    #expect(s.trial.entitled)
    let day = HomeSnapshot(state: s, log: [], now: date(2026, 12, 12, 15), calendar: london)
    #expect(day.band.card == .billing)
    #expect(day.billingUntil == grace)
    #expect(TonightBand.Item.billing.kind == .problem)
    run(&s, date(2026, 12, 12, 23), .windowStart)
    let night = HomeSnapshot(state: s, log: [], now: date(2026, 12, 12, 23), calendar: london)
    #expect(night.band.card == nil, "nothing about paying at night")
    run(&s, date(2026, 12, 13, 7, 30), .windowEnd)
    #expect(
      apply(store(.inBillingRetry, expires: date(2026, 12, 10, 15)), &s, date(2026, 12, 21, 9))
        == nil)
    run(&s, date(2026, 12, 21, 9))
    #expect(!s.trial.entitled)
    let off = HomeSnapshot(state: s, log: [], now: date(2026, 12, 21, 9), calendar: london)
    #expect(off.hero == .off(.billing))
    #expect(off.band.card == nil, "the state says it once")
  }

  /// Your sleep after Monthly lapsed shows the weeks, not the free nights from long ago (D163).
  @Test func yourSleepAfterMonthlyShowsTheWeek() {
    var s = subscriber(until: date(2026, 12, 1, 15))
    run(&s, date(2026, 12, 15, 9))
    #expect(!s.trial.entitled)
    let sleep = YourSleep(
      state: s, log: [], history: [], now: date(2026, 12, 15, 9), calendar: london)
    #expect(sleep.weekTitle != Copy.Purchase.eyebrow)
    s.trial.subscription = nil
    let free = YourSleep(
      state: s, log: [], history: [], now: date(2026, 12, 15, 9), calendar: london)
    #expect(free.weekTitle == Copy.Purchase.eyebrow)
  }

  /// The heads-up is only for a night that will lock.
  @Test func noHeadsUpForANightPastTheGrace() {
    let s = subscriber(until: date(2026, 12, 10, 15))
    let schedule = s.sleepBlock?.schedule ?? .everyDay(usual)
    #expect(
      HeadsUp.entitled(
        s.trial, at: date(2026, 12, 16, 22, 30), schedule: schedule, calendar: london,
        config: config))
    #expect(
      !HeadsUp.entitled(
        s.trial, at: date(2026, 12, 17, 22, 30), schedule: schedule, calendar: london,
        config: config))
  }

  /// Subscribed in the free nights: no pill, and their skips stop counting, as for a buyer.
  @Test func aSubscriberInTheFreeNightsSeesNoPill() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 12, 13, 15)
    s.trial.start = date(2026, 12, 13, 15)
    let now = date(2026, 12, 15, 15)
    #expect(HomeSnapshot(state: s, log: [], now: now, calendar: london).pill != nil)
    s.trial.subscription = Subscription(status: .active, until: date(2027, 1, 13, 15))
    run(&s, now)
    #expect(HomeSnapshot(state: s, log: [], now: now, calendar: london).pill == nil)
    #expect(!s.trial.counting)
  }

  /// A clock set forward ends nothing early: trusted time decides (D130), as for the free nights.
  @Test func aClockSetForwardDoesntEndIt() {
    let until = date(2026, 12, 20, 15)
    var s = subscriber(until: until)
    let wall = date(2026, 12, 15, 15)
    run(&s, wall, monotonic: boot(wall))
    run(&s, date(2027, 2, 1, 15), monotonic: boot(wall.addingTimeInterval(60)))
    #expect(s.trial.entitled)
    #expect(s.trial.subscription?.ended == nil)
  }
}
