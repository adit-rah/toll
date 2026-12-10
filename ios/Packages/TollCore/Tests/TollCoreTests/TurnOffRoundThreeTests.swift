import Foundation
import Testing

@testable import TollCore

/// D141 after the third review: the free nights are decided by trusted time, an end that can't be
/// read is an end, a block running out past them shows as on everywhere, and turned off until
/// turned on they end at their real last night.
struct TurnOffRoundThreeTests {
  /// Set up Monday 16 November at 9 am, home and at home, not bought.
  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.screenTimeAllowed = true
    return s
  }

  /// One free night used; the clock set nine days forward a minute later and Dusk opened; then
  /// set back. The free nights aren't over at any point.
  @Test func aClockSetForwardDoesntEndTheFreeNights() {
    var s = state()
    let noon = date(2026, 11, 17, 12)
    run(&s, noon, monotonic: boot(noon))
    let wall = date(2026, 11, 26, 12)
    run(&s, wall, .foreground, monotonic: boot(wall, shift: wall.timeIntervalSince(noon) - 60))
    #expect(s.trial.entitled)
    #expect(s.trial.ended == nil)
    let back = noon.addingTimeInterval(120)
    run(&s, back, .foreground, monotonic: boot(back))
    #expect(s.trial.entitled)
    #expect(s.trial.ended == nil)
  }

  /// A stored end that can't be read is an end: the free nights never start again.
  @Test func anEndThatCantBeReadIsAnEnd() {
    let json = """
      {"schema":11,"minReader":10,"setupFinishedAt":"2026-11-16T09:00:00Z",
      "trial":{"start":"2026-11-16T09:00:00Z","purchased":false,"entitled":false,"ended":"soon"}}
      """
    var s = DuskStore.reading(Data(json.utf8)).state
    #expect(s.trial.ended != nil)
    s.blocks = [sleepBlock()]
    run(&s, date(2026, 11, 17, 12))
    #expect(!s.trial.entitled)
  }

  /// The free nights end while a morning block is on: Blocks, the strip and Tonight's band treat
  /// it as on until it runs out.
  @Test func aBlockRunningOutShowsAsOn() throws {
    var s = state()
    var morning = studyBlock()
    morning.id = BlockID("morning")
    morning.place = nil
    morning.schedule = .everyDay(TimeWindow(start: time(6), end: time(9)))
    s.blocks.append(morning)
    for offset in 0..<6 {
      let night = date(2026, 11, 16, 22, 30).addingTimeInterval(TimeInterval(offset * 86_400))
      run(&s, night, .windowStart)
      run(&s, night.addingTimeInterval(8.5 * 3600), .windowEnd)
    }
    run(&s, date(2026, 11, 22, 22, 30), .windowStart)
    run(&s, date(2026, 11, 23, 6), .windowStart)
    let eight = date(2026, 11, 23, 8)
    run(&s, eight, .foreground)
    #expect(!s.trial.entitled)
    #expect(s.runtime.active[morning.id] != nil)
    let row = BlocksSnapshot.row(morning, state: s, now: eight, calendar: london)
    #expect(row.state == .on)
    let day = DayTimeline(state: s, now: eight, calendar: london, blocking: true)
    #expect(day.segments.contains { $0.block == morning.id && $0.state == .on })
    let home = HomeSnapshot(state: s, log: [], now: eight, calendar: london)
    #expect(home.otherBlock != nil)
    run(&s, date(2026, 11, 23, 9, 1), .windowEnd)
    #expect(
      BlocksSnapshot.row(morning, state: s, now: date(2026, 11, 23, 9, 1), calendar: london).state
        == .off)
  }
}
