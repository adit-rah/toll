import Foundation
import Testing

@testable import TollCore

/// The Lock Screen widget (D159): Tonight's state in one line, worked out ahead to each change.
/// The night is 10:30 pm to 7:00 am at home; 17 Nov 2026 is a Tuesday.
struct LockScreenTimelineTests {
  let config = TollConfig.defaults

  /// iOS and ICU put a narrow no-break space before am/pm.
  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }
  func lines(_ timeline: LockScreenTimeline) -> [String] {
    timeline.entries.compactMap { plain($0.line.text) }
  }
  func dates(_ timeline: LockScreenTimeline) -> [Date] { timeline.entries.map(\.date) }

  @Test func theEveningThenTheNightThenTheMorning() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(
      lines(timeline) == [
        "Apps lock at 10:30 pm", "Apps open at 7:00 am", "Apps lock at 10:30 pm",
        "Apps open at 7:00 am", "Apps lock at 10:30 pm",
      ])
    #expect(
      dates(timeline) == [
        now, date(2026, 11, 17, 22, 30), date(2026, 11, 18, 7), date(2026, 11, 18, 22, 30),
        date(2026, 11, 19, 7),
      ])
    // The night after next starts past the 36 hours it looks ahead: iOS asks again then.
    #expect(timeline.reloadAt == date(2026, 11, 19, 8))
    #expect(timeline.entries[1].line.glyph == .locked)
  }

  /// It says what Tonight says: the same state's glyph, at every entry.
  @Test func eachLineIsTonightsState() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    run(&state, now)
    for entry in LockScreenTimeline(state, now: now, calendar: london).entries {
      var then = state
      run(&then, entry.date)
      let tonight = HomeSnapshot(state: then, log: [], now: entry.date, calendar: london)
      #expect(entry.line.glyph == LockScreenLine.Glyph(tonight.hero))
    }
  }

  /// The lock's buffer before bed moves the time, as Tonight's does (D76).
  @Test func theLockStartsTheGapBeforeBed() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    state.gap.minutes = 30
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(lines(timeline).prefix(2) == ["Apps lock at 10:00 pm", "Apps open at 7:00 am"])
    #expect(timeline.entries[1].date == date(2026, 11, 17, 22))
  }

  /// A pause open: until it ends, then the night's end, as Tonight's hero says it.
  @Test func aPauseThenTheNight() {
    let asked = date(2026, 11, 17, 23)
    var state = setUp()
    run(&state, asked)
    _ = apply(.startDoor(), &state, asked)
    run(&state, asked, .doorChosen)
    let waiting = LockScreenTimeline(state, now: asked, calendar: london)
    #expect(
      lines(waiting).prefix(3) == [
        "Apps open at 7:00 am", "Paused until 11:11 pm", "Apps open at 7:00 am",
      ])
    #expect(
      dates(waiting).prefix(3) == [asked, date(2026, 11, 17, 23, 1), date(2026, 11, 17, 23, 11)])
  }

  /// Away from home: the night waits for home, and the line says so; the last place iOS gave is
  /// kept, since where the phone will be can't be known ahead.
  @Test func awayTheNightWaitsForHome() {
    let now = date(2026, 11, 17, 20)
    var state = setUp(home: false)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(
      lines(timeline).prefix(3) == [
        "Apps lock at 10:30 pm", "Apps lock when you're home", "Apps lock at 10:30 pm",
      ])
  }

  /// Another block on: Tonight's quiet line about it, under the night's, without its name.
  @Test func anotherBlockOnHasItsLine() {
    let now = date(2026, 11, 17, 11)
    var state = setUp()
    state.places.append(libraryPlace)
    state.blocks.append(studyBlock())
    state.presence[libraryPlace.id] = Presence(isInside: true, at: now)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(plain(timeline.entries[0].line.text) == "Apps lock at 10:30 pm")
    #expect(plain(timeline.entries[0].line.other) == "Another block on until 5:00 pm")
    #expect(
      plain(timeline.entries[0].line.spoken)
        == "Apps lock at 10:30 pm. Another block on until 5:00 pm")
    #expect(timeline.entries[1].date == date(2026, 11, 17, 17))
    #expect(timeline.entries[1].line.other == nil)
  }

  /// A start that isn't tonight names its day, and the line changes at midnight with it.
  @Test func aStartThatIsntTonightNamesItsDay() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    state.blocks[0].schedule = WeeklySchedule(rules: [.init(days: [.thursday], window: usual)])
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(
      lines(timeline).prefix(3) == [
        "Apps lock Thursday at 10:30 pm", "Apps lock tomorrow at 10:30 pm", "Apps lock at 10:30 pm",
      ])
    #expect(dates(timeline).prefix(3) == [now, date(2026, 11, 18, 0), date(2026, 11, 19, 0)])
  }

  /// Screen Time off for Dusk, as the app last recorded it: nothing can lock, and no line claims
  /// it will.
  @Test func screenTimeOffClaimsNothing() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 10, 20)
    state.screenTimeAllowed = false
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(timeline.entries[0].line.text == "Screen Time is off")
    #expect(timeline.entries[0].line.glyph == .broken)
  }

  /// Turned off until turned on (D141): "Dusk is off", and nothing else ahead.
  @Test func turnedOffSaysSo() {
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 10, 20)
    run(&state, now)
    #expect(apply(.turnOff(.untilOn), &state, now) == nil)
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london)
    #expect(lines(timeline) == ["Dusk is off"])
  }

  /// Before the first unlock after a restart the file can't be read: the line claims nothing and
  /// iOS asks again soon.
  @Test func unreadClaimsNothing() {
    let now = date(2026, 11, 17, 20)
    let timeline = LockScreenTimeline(nil, now: now, calendar: london)
    #expect(timeline.entries == [.init(date: now, line: .unread)])
    #expect(timeline.entries[0].line.text == "Dusk")
    #expect(timeline.reloadAt == date(2026, 11, 17, 20, 15))
  }

  @Test func nothingScheduled() {
    let now = date(2026, 11, 17, 20)
    let timeline = LockScreenTimeline(DuskState(), now: now, calendar: london)
    #expect(lines(timeline) == ["Nothing scheduled"])
  }

  /// At most `lockScreen.maxEntries` lines; iOS asks again at the first one left out.
  @Test func atMostTheEntriesAndTheHorizon() {
    var small = config
    small.lockScreen.maxEntries = 2
    let now = date(2026, 11, 17, 20)
    var state = setUp()
    run(&state, now)
    let timeline = LockScreenTimeline(state, now: now, calendar: london, config: small)
    #expect(timeline.entries.count == 2)
    #expect(timeline.reloadAt == date(2026, 11, 18, 7))
    #expect(dates(timeline) == dates(timeline).sorted())
  }

  @Test func reloadsNoSoonerThanItsRetry() {
    let now = date(2026, 11, 17, 22, 25)
    var state = setUp()
    run(&state, now)
    var tight = config
    tight.lockScreen.maxEntries = 1
    let timeline = LockScreenTimeline(state, now: now, calendar: london, config: tight)
    #expect(timeline.reloadAt == date(2026, 11, 17, 22, 40))
  }

  /// The app hands iOS a timeline only when it says something new, so a background wake spends
  /// none of the widget's reloads on the same lines.
  @Test func aNewTimelineOnlyWhenItSaysSomethingNew() {
    var state = setUp()
    run(&state, date(2026, 11, 17, 20))
    let handed = LockScreenTimeline(state, now: date(2026, 11, 17, 20), calendar: london)
    run(&state, date(2026, 11, 17, 21))
    let later = LockScreenTimeline(state, now: date(2026, 11, 17, 21), calendar: london)
    #expect(later.signature == handed.signature)
    state.blocks[0].schedule = .everyDay(TimeWindow(start: time(23), end: time(7)))
    #expect(
      LockScreenTimeline(state, now: date(2026, 11, 17, 21), calendar: london).signature
        != handed.signature)
  }

  /// No two entries in a row say the same: a change Tonight's state has (its line under the time)
  /// that the widget doesn't show adds none.
  @Test func noEntryRepeatsTheOneBefore() {
    var state = setUp()
    state.places.append(libraryPlace)
    state.blocks.append(studyBlock())
    state.presence[libraryPlace.id] = Presence(isInside: true, at: date(2026, 11, 17, 8))
    run(&state, date(2026, 11, 17, 8))
    let entries = LockScreenTimeline(state, now: date(2026, 11, 17, 8), calendar: london).entries
    for (before, after) in zip(entries, entries.dropFirst()) {
      #expect(before.line != after.line)
    }
  }
}
