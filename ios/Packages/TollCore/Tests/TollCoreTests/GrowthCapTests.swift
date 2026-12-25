import Foundation
import SleepModel
import Testing

@testable import Lock
@testable import TollCore

/// D135: growing stops at 60 whatever the target, so more is a fixed buffer chosen by hand; and
/// personal timing is offered and drawn only with recent sleep in Apple Health, with its offer
/// saying an answer is slow and may not come.
struct GrowthCapTests {
  /// A calm week's tally for the week before `week`.
  func calm(_ week: Date) -> Gap.Tally {
    var tally = Gap.Tally(week: week)
    for day in 0..<TollConfig.defaults.gap.smoothMinNights {
      tally.nights.insert(london.date(byAdding: .day, value: -7 + day, to: week) ?? week)
    }
    return tally
  }

  @Test func growingStopsAtSixtyWhateverTheTarget() {
    // A target fitted or chosen before D135 may be 90.
    var gap = Gap.growing(from: 60, to: 90)
    let monday = date(2026, 11, 23, 0)
    #expect(gap.judge(calm(monday), week: monday, calendar: london, config: .defaults) == 60)
    #expect(gap.next(TollConfig.defaults) == nil)
  }

  @Test func aChosenTargetIsAtMostSixtyAndFixedGoesToNinety() {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 15)
    let now = date(2026, 11, 17, 12)
    #expect(apply(.buffer(.before, .grows(30), target: 90), &state, now) == nil)
    #expect(state.gap.target == 60)
    #expect(apply(.buffer(.before, .fixed(90), target: nil), &state, now) == nil)
    #expect(state.gap.minutes == 90 && state.gap.mode == .fixed)
  }

  @Test func aFittedTargetPastSixtyIsOfferedAtSixty() {
    var suggestion = BufferSuggestion()
    suggestion.before = 75
    suggestion.fitted = [.before]
    let fit = Fit.suggested(sleep: nil, health: true, suggestion: suggestion)
    #expect(fit.before.target == 60)
  }

  /// Someone who fixed 75 by hand and answers the fit flow keeps 75, fixed.
  @Test func aBufferPastSixtyChosenByHandStaysFixed() {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 15)
    state.gap.minutes = 75
    state.after.offered = true
    let fit = Fit.existing(state)
    #expect(apply(.fit(fit), &state, date(2026, 11, 17, 12)) == nil)
    #expect(state.gap.minutes == 75 && state.gap.mode == .fixed)
  }

  // MARK: Personal timing needs Health's sleep

  @Test func healthNeedsFiveNightsOfSleepInTwoWeeks() {
    let now = date(2026, 11, 30, 15)
    let config = TollConfig.defaults
    #expect(config.timing.minSleepNights == 5 && config.timing.sleepLookbackDays == 14)
    let five = healthNights(from: date(2026, 11, 20, 0), count: 5)
    #expect(TimingRules.hasSleep(five, now: now, calendar: london))
    #expect(!TimingRules.hasSleep(Array(five.prefix(4)), now: now, calendar: london))
    // Older than two weeks doesn't count.
    let old = healthNights(from: date(2026, 11, 1, 0), count: 10)
    #expect(!TimingRules.hasSleep(old, now: now, calendar: london))
    // Nights without Health's sleep don't count.
    let bare = (0..<10).map { PastNight(night: date(2026, 11, 20 + $0, 0), ran: true) }
    #expect(!TimingRules.hasSleep(bare, now: now, calendar: london))
  }

  @Test func notOfferedWithoutHealthsSleep() {
    let state = TimingOfferTests.withHealth
    let at = date(2026, 11, 24, 15)
    #expect(Flows.due(state, now: at, calendar: london, history: [])?.id == nil)
    #expect(
      Flows.due(state, now: at, calendar: london, history: healthNights())?.id == Flows.timing.id)
    let setting = TimingSetting(state, sleep: [], now: at, calendar: london)
    #expect(setting.kind == .needsSleep)
    #expect(
      setting.detail == "Needs sleep in Apple Health on 5 of the last 14 nights. A watch adds it.")
  }

  @Test func noStartIsDrawnWithoutHealthsSleep() {
    var state = TimingTests.timed()
    let at = date(2026, 11, 23, 15)
    run(&state, at)
    #expect(TimingRules.ask(state, sleep: [], now: at, calendar: london) == nil)
    #expect(TimingRules.ask(state, sleep: healthNights(), now: at, calendar: london) != nil)
  }

  @Test func theOfferSaysItsSlowAndMayFindNothing() {
    #expect(
      Copy.Timing.cardDetail(30)
        == "Some weeks, apps could lock up to 30 min earlier or later. It's slow, and may find nothing."
    )
    #expect(
      Copy.Timing.slowDetail(TollConfig.defaults.timing.insightAfterNights)
        == "Nothing shows before 28 nights of sleep from Apple Health")
    #expect(
      TollConfig.defaults.timing.insightAfterNights == ModelArtifact.bundled().insight.minNights)
  }
}
