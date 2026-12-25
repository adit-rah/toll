import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D163's review: a night begun on the kept copy is never lifted part way when the app learns
/// Monthly ended (D141), setting the clock back doesn't bring a lapsed one back, a cancelled one
/// ends at its date, "none" is an answer, and the notice before the grace runs out.
struct SubscriptionReviewTests {
  let sleep = BlockID("sleep")
  let config = TollConfig.defaults

  func subscriber(_ subscription: Subscription) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 1, 12)
    s.trial.start = date(2026, 11, 1, 12)
    s.trial.subscription = subscription
    return s
  }

  func store(_ renewal: StoreReading.Renewal, expires: Date) -> Command {
    .store(StoreReading(monthly: .status(.init(renewal: renewal, expires: expires))))
  }

  /// The app's wall clock a second ahead of the anchored time: the end it stores is brought back
  /// to trusted now, never dropped and found again at `until`, before the night began.
  @Test func aWallClockAheadOfTheAnchorDoesntLiftTheNight() {
    let until = date(2026, 12, 12, 15)
    var s = subscriber(Subscription(status: .active, until: until))
    let bed = date(2026, 12, 16, 23)
    run(&s, bed, .windowStart, monotonic: boot(bed))
    #expect(s.runtime.active[sleep] != nil)
    let learned = date(2026, 12, 17, 1)
    #expect(apply(store(.expired, expires: until), &s, learned) == nil)
    // The anchored time reads a second behind the wall.
    run(&s, learned, .entitlement, monotonic: boot(learned, shift: 1))
    #expect(!s.trial.entitled)
    #expect(s.runtime.active[sleep] != nil, "never lifted part way (D141)")
    #expect(s.trial.subscription?.ended.map { $0 <= learned && $0 > bed } == true)
    run(&s, date(2026, 12, 17, 7, 5), .windowEnd)
    #expect(s.runtime.active.isEmpty)
  }

  /// The kept copy's grace ends mid-night with nothing reconciled, then StoreKit says it expired
  /// long before: the end is the copy's own lapse, after the night began.
  @Test func theGraceEndingMidNightThenExpiredLetsTheNightFinish() {
    let until = date(2026, 12, 10, 2)
    var s = subscriber(Subscription(status: .active, until: until))
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(s.runtime.active[sleep] != nil)
    let opened = date(2026, 12, 17, 3)
    #expect(apply(store(.expired, expires: until), &s, opened) == nil)
    #expect(s.trial.subscription?.ended == date(2026, 12, 17, 2))
    run(&s, opened, .foreground)
    #expect(s.runtime.active[sleep] != nil)
    run(&s, date(2026, 12, 17, 7, 5), .windowEnd)
    #expect(s.runtime.active.isEmpty)
    run(&s, date(2026, 12, 17, 23), .windowStart)
    #expect(s.runtime.active.isEmpty)
  }

  /// A refund still lifts it at once (D130).
  @Test func aRefundStillLiftsAtOnce() {
    var s = subscriber(Subscription(status: .active, until: date(2026, 12, 10, 2)))
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(
      apply(store(.revoked, expires: date(2026, 12, 10, 2)), &s, date(2026, 12, 17, 3)) == nil)
    run(&s, date(2026, 12, 17, 3), .entitlement)
    #expect(s.runtime.active.isEmpty)
  }

  /// Setting the clock back doesn't bring a lapsed subscription back for another grace; a fresh
  /// status from StoreKit decides again. Across a restart a far earlier clock drops the time seen,
  /// the accepted cost of a wrong clock at one start never holding a subscriber off (D163).
  @Test func settingTheClockBackDoesntReviveIt() {
    var s = subscriber(Subscription(status: .active, until: date(2026, 12, 1, 15)))
    let late = date(2026, 12, 12, 15)
    run(&s, late, monotonic: boot(late, id: "one"))
    #expect(!s.trial.entitled)
    // The same start, the clock set back to before the grace ran out; real time goes on.
    let back = date(2026, 12, 3, 15)
    let later = boot(late.addingTimeInterval(60), id: "one")
    run(&s, back, monotonic: later)
    #expect(!s.trial.entitled)
    run(&s, date(2026, 12, 3, 23), .windowStart, monotonic: later)
    #expect(s.runtime.active.isEmpty)
    #expect(apply(store(.subscribed, expires: date(2027, 1, 1, 15)), &s, back) == nil)
    run(&s, back, monotonic: later)
    #expect(s.trial.entitled)
  }

  /// Cancelled, it ends at its date: no week's grace, and Off says it ended, not that Dusk
  /// couldn't check.
  @Test func aCancelledOneEndsAtItsDate() {
    let until = date(2026, 12, 10, 15)
    var s = subscriber(Subscription(status: .active, until: until, renews: false))
    run(&s, date(2026, 12, 10, 14))
    #expect(s.trial.entitled)
    run(&s, date(2026, 12, 11, 9))
    #expect(!s.trial.entitled)
    #expect(s.trial.subscription?.lapse(config) == until)
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 12, 11, 9), calendar: london)
    #expect(home.hero == .off(.monthly(today: false)))
    #expect(
      SubscriptionNotice.notices(
        s, permission: .allowed, now: date(2026, 12, 1, 9), calendar: london
      ).isEmpty)
  }

  /// No Monthly transaction on this Apple Account: it ended, said so, and a night begun on the
  /// kept copy still runs to its end.
  @Test func noneFoundEndsItHonestly() {
    var s = subscriber(Subscription(status: .active, until: date(2026, 12, 20, 15)))
    run(&s, date(2026, 12, 16, 23), .windowStart)
    #expect(apply(.store(StoreReading(monthly: .none)), &s, date(2026, 12, 17, 1)) == nil)
    run(&s, date(2026, 12, 17, 1), .entitlement)
    #expect(s.runtime.active[sleep] != nil)
    #expect(s.trial.subscription?.status == .expired)
    run(&s, date(2026, 12, 17, 9))
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 12, 17, 9), calendar: london)
    #expect(home.hero == .off(.monthly(today: true)), "found at 1 am: this morning")
  }

  /// A day before the grace runs out, while it renews and nothing newer was heard: one notice,
  /// handed to iOS by the app and by the monitor's weekly replan alike.
  @Test func theNoticeComesADayBeforeTheGraceRunsOut() throws {
    let s = subscriber(Subscription(status: .active, until: date(2026, 12, 10, 15)))
    let notices = SubscriptionNotice.notices(
      s, permission: .allowed, now: date(2026, 12, 9, 9), calendar: london)
    let notice = try #require(notices.first)
    #expect(notice.at == date(2026, 12, 16, 12), "noon the day before, never in the night")
    #expect(notice.identifier.hasPrefix(SubscriptionNotice.kind))
    #expect(!notice.body.contains("!"))
    #expect(
      WeekTurn.notices(s, now: date(2026, 12, 9, 9), calendar: london).contains(notice))
    #expect(
      SubscriptionNotice.notices(
        s, permission: .denied, now: date(2026, 12, 9, 9), calendar: london
      ).isEmpty)
    #expect(
      SubscriptionNotice.notices(
        s, permission: .allowed, now: date(2026, 12, 16, 13), calendar: london
      ).isEmpty, "past")
    var bought = s
    bought.trial.purchased = true
    #expect(
      SubscriptionNotice.notices(
        bought, permission: .allowed, now: date(2026, 12, 9, 9), calendar: london
      ).isEmpty)
  }
}
