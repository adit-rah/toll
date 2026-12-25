import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D135: the week's changes said before the night they apply, with the lock's time, the week's
/// nights and why; the minutes on Monday's card agree with the time; a week's start drawn from the
/// turn; the heads-up saying a moved lock; Settings › Sleep's row for the week.
struct WeekLockTests {
  /// London's clock in US English, so dates and times read one way on every machine.
  static let us: Calendar = {
    var calendar = london
    calendar.locale = Locale(identifier: "en_US")
    return calendar
  }()

  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  /// Health and personal timing on since Monday 16 November, the buffer before sleep growing from
  /// 30 to 60: a calm week grows it to 45 at Monday 23 November's noon.
  static func grown() -> DuskState {
    var state = TimingTests.timed()
    run(&state, date(2026, 11, 16, 15))
    for day in 16...20 {
      run(&state, date(2026, 11, day, 22, 20), .windowStart)
      run(&state, date(2026, 11, day + 1, 7, 1), .windowEnd)
    }
    run(&state, date(2026, 11, 23, 12))
    return state
  }

  /// The same, with the week's start drawn 30 min earlier at 2 pm.
  static func grownAndHeld() -> DuskState {
    var state = grown()
    let hold = Timing.Hold(start: "2026-11-23", offset: -30, prob: 0.4, settled: false)
    #expect(apply(.hold(hold, generator: 42), &state, date(2026, 11, 23, 14)) == nil)
    return state
  }

  // MARK: Monday's card

  // MARK: The week's start

  /// The week's start is drawn from the turn at noon, after the buffers are judged, so Monday's
  /// card can say the whole lock once.
  @Test func aWeeksStartIsDrawnFromItsTurn() {
    var state = TimingTests.timed()
    run(&state, date(2026, 11, 23, 9))
    #expect(TimingRules.ask(state, now: date(2026, 11, 23, 9), calendar: london) == nil)
    run(&state, date(2026, 11, 23, 12, 5))
    #expect(
      TimingRules.ask(state, now: date(2026, 11, 23, 12, 5), calendar: london)?.night
        == "2026-11-23")
    // Later in the week, a week without a start still draws for the nights left.
    #expect(
      TimingRules.ask(state, now: date(2026, 11, 25, 15), calendar: london)?.night == "2026-11-25")
  }

  // MARK: The heads-up

  @Test func theHeadsUpSaysALockThatMoved() throws {
    let state = Self.grownAndHeld()
    let ups = HeadsUp.nights(
      state, screenTime: true, now: date(2026, 11, 23, 15), calendar: Self.us)
    let first = try #require(ups.first)
    #expect(plain(first.body) == "9:15 pm – 7:00 am · 75 min before sleep, was 30")
    #expect(plain(ups.dropFirst().first?.body) == "9:15 pm – 7:00 am")
  }

  @Test func theHeadsUpSaysTheWeeksStartEnding() throws {
    var state = Self.grownAndHeld()
    run(&state, date(2026, 11, 29, 15))
    let ups = HeadsUp.nights(
      state, screenTime: true, now: date(2026, 11, 29, 15), calendar: Self.us)
    #expect(plain(ups.first?.body) == "9:15 pm – 7:00 am")
    #expect(plain(ups.dropFirst().first?.body) == "9:45 pm – 7:00 am · 45 min before sleep, was 75")
  }

  // MARK: Settings › Sleep

}
