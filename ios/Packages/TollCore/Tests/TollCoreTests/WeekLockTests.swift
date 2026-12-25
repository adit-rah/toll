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

  func gapCard(_ kind: TonightCard, _ state: DuskState, _ now: Date) -> GapCard? {
    GapCard(kind, state: state, now: now, calendar: Self.us, config: .defaults)
  }

  // MARK: Monday's card

  @Test func mondaysCardGivesTheTimeTheNightsAndWhy() throws {
    let state = Self.grown()
    let card = try #require(gapCard(.gapWeek, state, date(2026, 11, 23, 13)))
    #expect(card.title == "This week, apps lock 45 min before sleep")
    #expect(
      plain(card.detail)
        == "Mon, Nov 23 – Sun, Nov 29 · 9:45 pm tonight · Up from 30 after a week with few pauses")
    #expect(card.action == "Keep 30 every night")
  }

  /// With the week's start held 30 min earlier, the minutes are the lock's, so they agree with the
  /// time; the buffer is named apart as the person's own time.
  @Test func mondaysMinutesAgreeWithTheTime() throws {
    let state = Self.grownAndHeld()
    let now = date(2026, 11, 23, 15)
    let home = HomeSnapshot(state: state, log: [], now: now, calendar: london)
    #expect(home.card == .gapWeek)
    #expect(home.hero == .tonight(start: date(2026, 11, 23, 21, 15), detail: home.heroDetail))
    let card = try #require(gapCard(.gapWeek, state, now))
    #expect(card.title == "This week, apps lock 75 min before sleep")
    #expect(
      plain(card.detail)
        == "Mon, Nov 23 – Sun, Nov 29 · 9:15 pm tonight · 30 min earlier than your own time, to learn what helps · Your own time is 45 min before sleep, up from 30 after a week with few pauses"
    )
  }

  @Test func answeringMondaysCardAnswersTheWeeksStartToo() {
    var state = Self.grownAndHeld()
    #expect(apply(.dismissCard(.gapWeek), &state, date(2026, 11, 23, 15)) == nil)
    let home = HomeSnapshot(state: state, log: [], now: date(2026, 11, 23, 15), calendar: london)
    #expect(home.card == nil)
  }

  // MARK: The week's start

  @Test func aHeldStartIsSaidFromItsDrawUntilNoonAfterItsFirstNight() throws {
    var state = TimingTests.held()
    func shown(_ at: Date) -> TonightCard? {
      HomeSnapshot(state: state, log: [], now: at, calendar: london).card
    }
    #expect(shown(date(2026, 11, 23, 16)) == .timingWeek)
    let words = try #require(gapCard(.timingWeek, state, date(2026, 11, 23, 16)))
    #expect(words.title == "This week, apps lock 60 min before sleep")
    #expect(
      plain(words.detail)
        == "Mon, Nov 23 – Sun, Nov 29 · 9:30 pm tonight · 30 min earlier than your own time, to learn what helps"
    )
    #expect(words.action == nil)
    #expect(shown(date(2026, 11, 24, 11)) == .timingWeek)
    #expect(shown(date(2026, 11, 24, 12)) == nil)
    #expect(apply(.dismissCard(.timingWeek), &state, date(2026, 11, 23, 16)) == nil)
    #expect(shown(date(2026, 11, 23, 16)) == nil)
  }

  @Test func aNewStartAwayFromTheirOwnIsSaidAgain() {
    // A fixed buffer, so Monday's turn changes only the start.
    var fixed = Gap.none(target: 60)
    fixed.minutes = 30
    var state = TimingTests.held(before: fixed)
    #expect(apply(.dismissCard(.timingWeek), &state, date(2026, 11, 23, 16)) == nil)
    for day in 23...29 {
      run(&state, date(2026, 11, day, 21, 40), .windowStart)
      run(&state, date(2026, 11, day + 1, 7, 1), .windowEnd)
    }
    let monday = date(2026, 11, 30, 13)
    run(&state, monday)
    let later = Timing.Hold(start: "2026-11-30", offset: 30, prob: 0.3, settled: false)
    #expect(apply(.hold(later, generator: 43), &state, monday) == nil)
    let home = HomeSnapshot(state: state, log: [], now: monday, calendar: london)
    #expect(home.card == .timingWeek)
  }

  @Test func theirOwnTimeIsNotAnnounced() {
    var state = TimingTests.timed()
    let monday = date(2026, 11, 23, 15)
    run(&state, monday)
    let own = Timing.Hold(start: "2026-11-23", offset: 0, prob: 0.3, settled: false)
    #expect(apply(.hold(own, generator: 42), &state, monday) == nil)
    #expect(HomeSnapshot(state: state, log: [], now: monday, calendar: london).card == nil)
  }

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

  @Test func settingsSaysTheWeekAndTheChangeToCome() throws {
    var state = TimingTests.timed()
    state.timing.on = false
    run(&state, date(2026, 11, 16, 15))
    let row = try #require(
      WeekLock(settings: state, now: date(2026, 11, 18, 15), calendar: Self.us))
    #expect(row.title == "This week, apps lock 30 min before sleep")
    #expect(
      row.detail
        == "Mon, Nov 16 – Sun, Nov 22 · Can grow to 45 min from Mon, Nov 23, if this week has few pauses"
    )
  }

  @Test func settingsSaysTheWeeksChangeAndStart() throws {
    let state = Self.grownAndHeld()
    let row = try #require(
      WeekLock(settings: state, now: date(2026, 11, 25, 15), calendar: Self.us))
    #expect(row.title == "This week, apps lock 75 min before sleep")
    #expect(
      row.detail
        == "Mon, Nov 23 – Sun, Nov 29 · 30 min earlier than your own time, to learn what helps · Your own time is 45 min before sleep, up from 30 after a week with few pauses · Can grow to 60 min from Mon, Nov 30, if this week has few pauses"
    )
  }

  @Test func afterAnEaseItTakesTwoCalmWeeks() throws {
    var state = TimingTests.timed()
    state.timing.on = false
    state.gap.eased = true
    run(&state, date(2026, 11, 16, 15))
    let row = try #require(
      WeekLock(settings: state, now: date(2026, 11, 18, 15), calendar: Self.us))
    #expect(
      row.detail.hasSuffix("Can grow to 45 min from Mon, Nov 30, after 2 weeks with few pauses"))
  }

  @Test func nothingToSayWhenNothingChangesByItself() {
    var fixed = TimingTests.timed(before: .none(target: 60))
    fixed.timing.on = false
    fixed.gap.minutes = 30
    #expect(WeekLock(settings: fixed, now: date(2026, 11, 18, 15), calendar: Self.us) == nil)
    var top = TimingTests.timed(before: .growing(from: 60, to: 60))
    top.timing.on = false
    #expect(WeekLock(settings: top, now: date(2026, 11, 18, 15), calendar: Self.us) == nil)
  }
}
