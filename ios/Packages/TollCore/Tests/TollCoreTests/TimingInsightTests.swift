import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The sleep model's insight on screen (#189, #182): Your sleep states it, sooner or later, with
/// its range in the sentence and Apple Health named, or says Dusk is still learning; Tonight's
/// settled week points to it; and nothing says "because" (D138).
struct TimingInsightTests {
  static let sooner = ModelReading.Insight(minutes: 12.4, low: 5.2, high: 19.1, nights: 34)
  static let later = ModelReading.Insight(minutes: -8.4, low: -14.2, high: -2.6, nights: 41)

  static func settled(_ offset: Int) -> Timing.Hold {
    Timing.Hold(start: "2026-11-23", offset: offset, prob: 0.93, settled: true)
  }

  func sleep(_ state: DuskState, _ model: ModelReading?) -> YourSleep {
    YourSleep(
      state: state, log: [], history: [], now: date(2026, 11, 23, 15), calendar: london,
      model: model)
  }

  // MARK: Tonight

  @Test func aSettledWeekPointsToWhatWasFound() throws {
    let state = TimingTests.held(Self.settled(-30))
    let model = ModelReading(nights: 34, insight: Self.sooner)
    let home = HomeSnapshot(
      state: state, log: [], now: date(2026, 11, 23, 15), calendar: london, model: model)
    let held = try #require(home.heldStart)
    #expect(held.found)
    #expect(held.text == "30 min earlier this week, from what Dusk found")
    #expect(
      held.spoken == "30 minutes earlier this week, from what Dusk found. It's on Your sleep.")
  }

  @Test func laterAsleepSettlesLater() {
    let state = TimingTests.held(Self.settled(30))
    let held = HeldStart(state, insight: Self.later)
    #expect(held?.text == "30 min later this week, from what Dusk found")
  }

  /// A week drawn to learn says so, even once an insight shows mid-week (D66 settles only at a
  /// week's start).
  @Test func aWeekDrawnToLearnSaysSo() {
    let state = TimingTests.held(TimingTests.earlier)
    let held = HeldStart(state, insight: Self.sooner)
    #expect(held?.found == false)
    #expect(held?.text == "30 min earlier this week, to learn what helps")
  }

  /// The insight stopped holding (`PersonState.shown` fell away): the week keeps its start until
  /// Sunday, and the line goes back to learning, saying nothing of what left.
  @Test func anInsightThatStopsHoldingLeavesQuietly() {
    let state = TimingTests.held(Self.settled(-30))
    #expect(HeldStart(state, insight: nil)?.text == "30 min earlier this week, to learn what helps")
    #expect(sleep(state, ModelReading(nights: 52)).finding == nil)
  }

  /// A settled person's week of exploring (D99, 7%) on the other side is a week to learn.
  @Test func exploringTheOtherSideIsLearning() {
    let state = TimingTests.held(Self.settled(30))
    #expect(HeldStart(state, insight: Self.sooner)?.found == false)
  }

  /// One line at the default size, so the time above it doesn't move (D105, `theReasonIsShort`).
  @Test func theFoundReasonIsShort() {
    for offset in TollConfig.defaults.timing.offsets where offset != 0 {
      #expect(Copy.Timing.heldFound(offset).count <= 46)
    }
  }

  // MARK: Your sleep

  /// The range sits in the sentence, the weeks compared say what was measured, and Apple Health is
  /// named; the headline gives the way with no number (D138).
  @Test func soonerAsleep() throws {
    let finding = try #require(
      sleep(TimingTests.held(Self.settled(-30)), ModelReading(nights: 34, insight: Self.sooner))
        .finding)
    #expect(finding.sooner)
    #expect(finding.value == "Asleep sooner")
    #expect(
      finding.line
        == "In weeks when apps locked 30 min earlier, you fell asleep 5 to 19 min sooner.")
    #expect(finding.detail == "From 34 nights of sleep in Apple Health")
    #expect(
      finding.spoken
        == "Asleep sooner. In weeks when apps locked 30 minutes earlier, you fell asleep 5 to 19 minutes sooner. From 34 nights of sleep in Apple Health."
    )
  }

  /// Later is said as plainly as sooner, with the range's smaller end first.
  @Test func laterAsleep() throws {
    let sleep = sleep(
      TimingTests.held(Self.settled(30)), ModelReading(nights: 41, insight: Self.later))
    let finding = try #require(sleep.finding)
    #expect(!finding.sooner)
    #expect(finding.value == "Asleep later")
    #expect(
      finding.line
        == "In weeks when apps locked 30 min earlier, you fell asleep 3 to 14 min later.")
    #expect(finding.detail == "From 41 nights of sleep in Apple Health")
    #expect(sleep.learning == nil)
  }

  /// The range never reaches zero (the zero test is stricter), so it never reads "0"; ends that
  /// round alike read as one number.
  @Test func theRangeNeverReadsZero() throws {
    let close = ModelReading.Insight(minutes: 6, low: 0.3, high: 11.7, nights: 60)
    let finding = try #require(
      sleep(TimingTests.timed(), ModelReading(nights: 60, insight: close)).finding)
    #expect(finding.line.hasSuffix("you fell asleep 1 to 12 min sooner."))
    let narrow = ModelReading.Insight(minutes: 9, low: 8.6, high: 9.4, nights: 60)
    let one = try #require(
      sleep(TimingTests.timed(), ModelReading(nights: 60, insight: narrow)).finding)
    #expect(one.line.hasSuffix("you fell asleep 9 min sooner."))
  }

  @Test func withTimingOnAndNothingFoundItSaysItIsLearning() {
    let sleep = sleep(TimingTests.held(), ModelReading(nights: 12))
    #expect(sleep.finding == nil)
    #expect(
      sleep.learning
        == "Dusk is still learning what helps your sleep, from 12 nights of sleep in Apple Health so far. Anything it finds shows here."
    )
    // Before the model has been read, or with no usable night yet: no count.
    #expect(
      self.sleep(TimingTests.timed(), nil).learning
        == "Dusk is still learning what helps your sleep. Anything it finds shows here.")
    #expect(
      self.sleep(TimingTests.timed(), ModelReading(nights: 1)).learning?.contains(
        "from 1 night of sleep in Apple Health so far") == true)
  }

  /// Past the nights the model needs, nothing found is said as that, not as still learning (D138).
  @Test func pastTheNightsNeededNothingClearIsSaid() {
    let enough = TollConfig.defaults.timing.insightAfterNights
    #expect(
      sleep(TimingTests.held(), ModelReading(nights: enough)).learning
        == "Nothing clear yet from 28 nights of sleep in Apple Health. Dusk keeps comparing, and anything it finds shows here."
    )
    #expect(
      sleep(TimingTests.held(), ModelReading(nights: enough - 1)).learning?.hasPrefix(
        "Dusk is still learning") == true)
  }

  /// Someone who never chose timing hears nothing about learning; an insight from weeks when it
  /// was on is still a fact about their nights.
  @Test func withTimingOffOnlyAnInsightShows() {
    var state = TimingTests.timed()
    state.timing.on = false
    #expect(sleep(state, ModelReading(nights: 30)).learning == nil)
    #expect(sleep(state, ModelReading(nights: 30)).finding == nil)
    #expect(sleep(state, ModelReading(nights: 34, insight: Self.sooner)).finding != nil)
  }

  /// No sentence says "because" (D138): the insight compares weeks, and a few weeks can each hold
  /// something else that moved sleep.
  @Test func nothingSaysBecause() throws {
    let because = try CopyTermsTests.copyLiterals().filter {
      $0.1.lowercased().contains("because")
    }
    #expect(because.isEmpty, "\(because)")
  }
}
