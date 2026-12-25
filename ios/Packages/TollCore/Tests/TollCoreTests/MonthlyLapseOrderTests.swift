import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The morning Monthly lapses is the free nights' end again (D163): one thing at a time. Lapsed,
/// Tonight is Off and its one button, nothing else; renewed that morning, last night's row comes
/// back as on any morning.
struct MonthlyLapseOrderTests {
  let sleep = BlockID("sleep")

  /// Subscribed through Wednesday 16 December 9 am, set up in November; nights to the 16th ran,
  /// the last ending on Thursday 17th at 7 am. Dusk opens at 7:30 and StoreKit says it expired.
  var state: DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 1, 12)
    s.trial.start = date(2026, 11, 1, 12)
    s.trial.subscription = Subscription(status: .active, until: date(2026, 12, 16, 9))
    return s
  }

  var week: [Transition] {
    (10...16).flatMap { day in
      [
        line(date(2026, 12, day, 22, 30), .windowStart, active: [sleep]),
        line(date(2026, 12, day + 1, 7), .windowEnd, active: []),
      ]
    }
  }

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true, inWindow: true,
      entitled: true, door: nil, active: active)
  }

  func expired(at: Date) -> Command {
    .store(
      StoreReading(monthly: .status(.init(renewal: .expired, expires: date(2026, 12, 16, 9)))))
  }

  @Test func lapsedTheMorningIsOffAlone() {
    var s = state
    #expect(apply(expired(at: date(2026, 12, 17, 7, 30)), &s, date(2026, 12, 17, 7, 30)) == nil)
    let morning = date(2026, 12, 17, 8, 10)
    run(&s, morning)
    #expect(!s.trial.entitled)
    let tonight = HomeSnapshot(state: s, log: week, now: morning, calendar: london)
    #expect(tonight.hero == .off(.monthly(today: true)))
    #expect(tonight.band.isEmpty)
    #expect(tonight.lastNight == nil)
    #expect(tonight.pill == nil, "the free nights were long over")
    #expect(Flows.due(s, now: date(2026, 12, 17, 15), calendar: london) == nil)
    // The next day it's no longer "this morning".
    let later = HomeSnapshot(state: s, log: week, now: date(2026, 12, 18, 9), calendar: london)
    #expect(later.hero == .off(.monthly(today: false)))
  }

  @Test func renewedThatMorningLastNightComesBack() throws {
    var s = state
    #expect(apply(expired(at: date(2026, 12, 17, 7, 30)), &s, date(2026, 12, 17, 7, 30)) == nil)
    run(&s, date(2026, 12, 17, 7, 31))
    let renewed = Command.store(
      StoreReading(monthly: .status(.init(renewal: .subscribed, expires: date(2027, 1, 17, 8)))))
    #expect(apply(renewed, &s, date(2026, 12, 17, 8)) == nil)
    let after = date(2026, 12, 17, 8, 10)
    run(&s, after)
    #expect(s.trial.entitled)
    let tonight = HomeSnapshot(state: s, log: week, now: after, calendar: london)
    #expect(tonight.lastNight != nil)
    if case .off = tonight.hero { Issue.record("on again") }
  }
}
