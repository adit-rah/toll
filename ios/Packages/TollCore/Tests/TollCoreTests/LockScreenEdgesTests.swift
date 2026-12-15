import Foundation
import Testing

@testable import TollCore

/// The Lock Screen widget's timeline across what spec §11 asks rules to survive (D159): a change
/// of time zone, daylight saving both ways, a night that starts after midnight (D151), Dusk off
/// for a week (D141) and the free nights' end (P-2). The night is 10:30 pm to 7:00 am at home.
struct LockScreenEdgesTests {
  func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }
  func lines(_ timeline: LockScreenTimeline) -> [String] {
    timeline.entries.map { plain($0.line.text) }
  }

  /// Locked in London, then in New York mid-lock: the lock is held to London's 7:00 am, 2:00 am
  /// there (D148), and New York's own night, starting before it ends, carries it to 7:00 am.
  @Test func londonToNewYork() {
    let newYork = calendar("America/New_York")
    var state = setUp()
    run(&state, date(2026, 11, 17, 23))
    let now = date(2026, 11, 17, 23, 30)
    run(&state, now, calendar: newYork)
    let timeline = LockScreenTimeline(state, now: now, calendar: newYork)
    #expect(
      lines(timeline).prefix(3) == [
        "Apps open at 2:00 am", "Apps open at 7:00 am", "Apps lock at 10:30 pm",
      ])
    #expect(
      timeline.entries.map(\.date).prefix(3) == [
        now, date(2026, 11, 17, 22, 30, in: "America/New_York"),
        date(2026, 11, 18, 7, in: "America/New_York"),
      ])
  }

  /// The clocks go forward on 29 March: the night still ends at 7:00 by the clock, an hour
  /// sooner in real time.
  @Test func daylightSavingForward() {
    let now = date(2026, 3, 28, 20)
    var state = setUp(at: now)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(
      lines(timeline).prefix(3) == [
        "Apps lock at 10:30 pm", "Apps open at 7:00 am", "Apps lock at 10:30 pm",
      ])
    #expect(timeline.entries[2].date == date(2026, 3, 29, 7))
    #expect(timeline.entries[2].date.timeIntervalSince(timeline.entries[1].date) == 7.5 * 3600)
  }

  /// And back on 25 October: an hour longer.
  @Test func daylightSavingBack() {
    let now = date(2026, 10, 24, 20)
    var state = setUp(at: now)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(timeline.entries[2].date == date(2026, 10, 25, 7))
    #expect(timeline.entries[2].date.timeIntervalSince(timeline.entries[1].date) == 9.5 * 3600)
    #expect(plain(timeline.entries[1].line.text) == "Apps open at 7:00 am")
  }

  /// Weekends after midnight (D151): Friday evening's night is the late one, "at 12:30 am" said as
  /// tonight's, and Sunday's is the weeknights' again.
  @Test func aNightAfterMidnight() {
    var state = setUp()
    let late = TimeWindow(start: time(0, 30), end: time(8, 30))
    state.blocks[0].schedule = WeeklySchedule(rules: [
      .init(nights: [.sunday, .monday, .tuesday, .wednesday, .thursday], window: usual),
      .init(nights: [.friday, .saturday], window: late),
    ])
    let now = date(2026, 11, 20, 20)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(
      lines(timeline) == [
        "Apps lock at 12:30 am", "Apps open at 8:30 am", "Apps lock at 12:30 am",
        "Apps open at 8:30 am",
      ])
    #expect(timeline.entries[1].date == date(2026, 11, 21, 0, 30))
  }

  /// Off for a week (D141): "Dusk is off", and nothing ahead claims a lock.
  @Test func offForAWeek() {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 10, 20)
    let now = date(2026, 11, 17, 12)
    run(&state, now)
    #expect(apply(.turnOff(.week), &state, now) == nil)
    run(&state, now)
    #expect(lines(LockScreenTimeline(state, now: now, calendar: london)) == ["Dusk is off"])
  }

  /// The free nights end with the seventh night (P-2): from its end, off, with Dusk closed.
  @Test func theFreeNightsEnd() {
    var state = setUp()
    state.trial.start = date(2026, 11, 17, 15)
    let now = date(2026, 11, 23, 20)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(lines(timeline) == ["Apps lock at 10:30 pm", "Apps open at 7:00 am", "Dusk is off"])
    #expect(timeline.entries[2].date == date(2026, 11, 24, 7))
    #expect(timeline.entries[2].line.glyph == .off)
  }

  /// An edit to the night made while it's locked waits for its end (B-3). The widget's own
  /// reconcile applies it there, as the monitor's does, so the line after the end already has the
  /// new hours, with Dusk closed and no reload.
  @Test func anEditHeldForTheNightsEndShowsAtTheEnd() {
    let now = date(2026, 11, 17, 23)
    var state = setUp()
    run(&state, now)
    var later = state.blocks[0]
    later.schedule = .everyDay(TimeWindow(start: time(23, 30), end: time(7)))
    #expect(apply(.saveBlock(later), &state, now) == nil)
    #expect(state.pending[later.id] != nil)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(lines(timeline).prefix(2) == ["Apps open at 7:00 am", "Apps lock at 11:30 pm"])
    #expect(timeline.entries[1].date == date(2026, 11, 18, 7))
  }
}
