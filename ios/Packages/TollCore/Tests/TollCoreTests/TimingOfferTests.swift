import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Personal timing offered (D65, #171): once, after the first week, only with Health chosen, at a
/// calm moment; Tonight says why when a week's start isn't the person's own; Settings › Sleep has
/// its switch, which needs Health.
struct TimingOfferTests {
  /// Set up on Monday 16 November at 3 pm, the night 10:30 pm to 7 am, with Health chosen.
  static var withHealth: DuskState {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 15)
    state.trial.start = date(2026, 11, 16, 15)
    state.trial.purchased = true
    state.health = true
    return state
  }

  func due(_ state: DuskState, _ now: Date, sleep: [PastNight] = healthNights()) -> String? {
    Flows.due(state, now: now, calendar: london, history: sleep)?.id
  }

  /// From the day after the seventh night ended: that morning is the free nights' last.
  @Test func offeredOnceTheFirstWeekHasEnded() {
    let state = Self.withHealth
    // Six nights have ended by Sunday afternoon; the seventh ends on Monday morning.
    #expect(Flows.nightsEnded(state, now: date(2026, 11, 22, 15), calendar: london) == 6)
    #expect(due(state, date(2026, 11, 22, 15)) == nil)
    #expect(due(state, date(2026, 11, 23, 15)) == nil)
    #expect(due(state, date(2026, 11, 24, 8, 10)) == Flows.timing.id)
  }

  /// The first week's end, looked for only in the weeks it can fall in (D158): the same morning
  /// as the whole list since setup gives, a year on, for a night every day or once a week.
  @Test func theFirstWeekEndsWhereTheWholeListSays() {
    let now = date(2027, 11, 20, 15)
    for days in [Weekday.all, [.wednesday], Weekday.weekendNights] {
      var state = Self.withHealth
      state.blocks[0].schedule = WeeklySchedule(rules: [.init(days: days, window: usual)])
      let all = state.blocks[0].schedule.ends(
        after: date(2026, 11, 16, 15), through: now, calendar: london)
      #expect(
        Flows.weekEnded(state, now: now, calendar: london, config: .defaults) == all[6])
    }
  }

  /// A week whose only night doesn't happen: Sunday nights 1:00 to 1:20 am, and on 28 March 2027
  /// London's clocks skip 1 am. The seventh end comes a week later than the weeks it's first
  /// looked for in, and the whole list still finds it (D158).
  @Test func aNightSkippedByTheClockStillCounts() {
    var state = Self.withHealth
    state.setupFinishedAt = date(2027, 2, 14, 12)
    state.blocks[0].schedule = WeeklySchedule(rules: [
      .init(days: [.sunday], window: TimeWindow(start: time(1), end: time(1, 20)))
    ])
    let now = date(2027, 6, 1, 15)
    let all = state.blocks[0].schedule.ends(
      after: date(2027, 2, 14, 12), through: now, calendar: london)
    #expect(all[6] == date(2027, 4, 11, 1, 20))
    #expect(Flows.weekEnded(state, now: now, calendar: london, config: .defaults) == all[6])
  }

  @Test func onlyWithHealthChosen() {
    var state = Self.withHealth
    state.health = false
    #expect(due(state, date(2026, 11, 24, 15)) == nil)
  }

  @Test func onlyAtACalmMoment() {
    let state = Self.withHealth
    #expect(due(state, date(2026, 11, 23, 23)) == nil)
    // The band's hour before the lock.
    #expect(due(state, date(2026, 11, 23, 21, 45)) == nil)
    #expect(due(state, date(2026, 11, 24, 8, 10)) == Flows.timing.id)
  }

  @Test func notForSomeoneWhoAlreadyTurnedItOn() {
    var state = Self.withHealth
    #expect(apply(.timing(true), &state, date(2026, 11, 20, 15)) == nil)
    #expect(due(state, date(2026, 11, 24, 15)) == nil)
  }

  /// Fit Dusk to your sleep comes first for someone from before #144; this waits for another day.
  @Test func theFitComesFirst() {
    var state = Self.withHealth
    state.after.offered = true
    #expect(due(state, date(2026, 11, 24, 15)) == Flows.fitSleep.id)
    _ = Flows.record(
      Flows.fitSleep.id, version: 1, .answered, in: &state, now: date(2026, 11, 24, 15))
    state.after.offered = false
    #expect(due(state, date(2026, 11, 24, 16)) == nil)
    #expect(due(state, date(2026, 11, 25, 15)) == Flows.timing.id)
  }

  @Test func turningItOnAnswersItForGood() {
    var state = Self.withHealth
    let at = date(2026, 11, 24, 15)
    #expect(apply(.timing(true), &state, at) == nil)
    #expect(apply(.flow(id: Flows.timing.id, version: 1, .answered), &state, at) == nil)
    #expect(state.timing.on)
    // Turned off later in Settings, it isn't offered again.
    #expect(apply(.timing(false), &state, date(2026, 11, 26, 15)) == nil)
    #expect(due(state, date(2026, 11, 27, 15)) == nil)
  }

  @Test func keepingTheirOwnTimeAnswersItAndChangesNothing() {
    var state = Self.withHealth
    #expect(
      apply(.flow(id: Flows.timing.id, version: 1, .answered), &state, date(2026, 11, 24, 15))
        == nil)
    #expect(!state.timing.on)
    #expect(due(state, date(2026, 11, 25, 15)) == nil)
  }

  @Test func putOffForGoodItStaysOff() {
    var state = Self.withHealth
    let offers = TollConfig.defaults.flows.offers
    var defaults: [Command] = []
    for day in 0..<offers {
      let at = date(2026, 11, 24 + day, 15)
      #expect(due(state, at) == Flows.timing.id)
      defaults = Flows.record(Flows.timing.id, version: 1, .notNow, in: &state, now: at)
    }
    #expect(defaults.isEmpty)
    #expect(state.flows[Flows.timing.id]?.outcome == .defaulted)
    #expect(!state.timing.on)
    #expect(due(state, date(2026, 11, 30, 15)) == nil)
  }

  // MARK: Tonight's reason

  @Test func tonightSaysWhyAWeeksStartMoved() throws {
    let state = TimingTests.held()
    let home = HomeSnapshot(state: state, log: [], now: date(2026, 11, 23, 15), calendar: london)
    #expect(home.hero.start == date(2026, 11, 23, 21, 30))
    let held = try #require(home.heldStart)
    #expect(held.offset == -30)
    #expect(held.text == "30 min earlier this week, to learn what helps")
    #expect(held.spoken == "30 minutes earlier this week, to learn what helps your sleep")
  }

  @Test func laterReadsLater() {
    let state = TimingTests.held(TimingTests.later)
    #expect(HeldStart(state)?.text == "30 min later this week, to learn what helps")
  }

  @Test func noReasonOnTheirOwnTimeOrOnceLocked() {
    let own = TimingTests.timed()
    let evening = HomeSnapshot(state: own, log: [], now: date(2026, 11, 23, 15), calendar: london)
    #expect(evening.heldStart == nil)
    var locked = TimingTests.held()
    run(&locked, date(2026, 11, 23, 22))
    let night = HomeSnapshot(state: locked, log: [], now: date(2026, 11, 23, 22), calendar: london)
    #expect(night.heldStart == nil)
  }

  /// The line takes the minutes-before-sleep line's place, so it must stay one line: the time
  /// above it doesn't move (D105). At the default size about 48 characters fit a 375 pt phone.
  @Test func theReasonIsShort() {
    for offset in TollConfig.defaults.timing.offsets where offset != 0 {
      #expect(Copy.Timing.held(offset).count <= 46)
    }
  }

  // MARK: Settings › Sleep

  func setting(_ state: DuskState, sleep: [PastNight] = healthNights()) -> TimingSetting {
    TimingSetting(state, sleep: sleep, now: date(2026, 11, 24, 15), calendar: london)
  }

  @Test func theSwitchNeedsHealth() {
    var state = Self.withHealth
    state.health = false
    #expect(setting(state).kind == .needsHealth)
    #expect(setting(Self.withHealth).kind == .off)
    #expect(
      setting(Self.withHealth).detail
        == "Some weeks, up to 30 min earlier or later. It's slow, and may find nothing.")
  }

  @Test func onItSaysThisWeeksStart() {
    #expect(setting(TimingTests.timed()).detail == "This week: your own time")
    #expect(setting(TimingTests.held()).kind == .on)
    #expect(setting(TimingTests.held()).detail == "This week: 30 min earlier")
  }
}

extension HomeSnapshot.Hero {
  fileprivate var start: Date? {
    if case .tonight(let start, _) = self { start } else { nil }
  }
}
