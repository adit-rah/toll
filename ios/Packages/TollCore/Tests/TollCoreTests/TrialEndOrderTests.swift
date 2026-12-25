import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The morning the 7 free nights end is also the first week's (P-2, D79, D112): one thing at a
/// time. Unbought, Tonight is the trial's end and the purchase, and nothing else; bought that
/// morning, last night's card brings the 7-night landmark; personal timing waits for the next day.
struct TrialEndOrderTests {
  let sleep = BlockID("sleep")

  /// Set up on Tuesday 17 November at 3 pm with Health chosen; nights 1 to 7 ran, and the 7th
  /// ended on Tuesday 24th at 7 am.
  var state: DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 17, 15)
    s.trial.start = date(2026, 11, 17, 15)
    s.health = true
    return s
  }

  var week: [Transition] {
    (17...23).flatMap { day in
      [
        line(date(2026, 11, day, 22, 30), .windowStart, active: [sleep]),
        line(date(2026, 11, day + 1, 7), .windowEnd, active: []),
      ]
    }
  }

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true, inWindow: true,
      entitled: true, door: nil, active: active)
  }

  func home(_ state: DuskState, _ now: Date) -> HomeSnapshot {
    HomeSnapshot(
      state: state, log: week, now: now, calendar: london,
      flow: Flows.due(state, now: now, calendar: london, history: healthNights())?.id)
  }

  @Test func unboughtTheMorningIsThePurchaseAlone() {
    var s = state
    let morning = date(2026, 11, 24, 8, 10)
    run(&s, morning)
    #expect(!s.trial.entitled)
    #expect(Flows.nightsEnded(s, now: morning, calendar: london) == 7)
    let tonight = home(s, morning)
    #expect(tonight.hero == .off(.freeNights(today: true)))
    #expect(tonight.band.isEmpty)
    #expect(tonight.lastNight == nil)
    // Not the next day either while it stays unbought.
    #expect(Flows.due(s, now: date(2026, 11, 25, 15), calendar: london) == nil)
  }

  @Test func boughtThatMorningTheLandmarkComesThenTimingTheNextDay() throws {
    var s = state
    let morning = date(2026, 11, 24, 8, 10)
    run(&s, morning)
    #expect(apply(boughtLegacy, &s, date(2026, 11, 24, 8, 12)) == nil)
    let after = date(2026, 11, 24, 8, 15)
    run(&s, after)
    #expect(s.trial.entitled)
    let tonight = home(s, after)
    #expect(tonight.band.card == nil)
    let last = try #require(tonight.lastNight)
    #expect(last.landmark?.nights == 7)
    #expect(Flows.due(s, now: date(2026, 11, 24, 15), calendar: london) == nil)
    #expect(
      Flows.due(s, now: date(2026, 11, 25, 8, 10), calendar: london, history: healthNights())?.id
        == Flows.timing.id)
  }

  /// Bought on a later day: timing can follow the purchase on that day, once the sheet is gone.
  @Test func boughtLaterTimingFollows() {
    var s = state
    run(&s, date(2026, 11, 26, 15))
    #expect(Flows.due(s, now: date(2026, 11, 26, 15), calendar: london) == nil)
    #expect(apply(boughtLegacy, &s, date(2026, 11, 26, 15, 1)) == nil)
    run(&s, date(2026, 11, 26, 15, 1))
    #expect(
      Flows.due(s, now: date(2026, 11, 26, 15, 2), calendar: london, history: healthNights())?.id
        == Flows.timing.id)
  }
}
