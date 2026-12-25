import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D140, after review: a day sleep stays one night after midnight, in This week's bars, and when
/// only the buffer before bed takes the lock past noon; the buffers' tally keys by bed.
struct DaytimeSleepEdgesTests {
  let sleep = BlockID("sleep")
  let day = TimeWindow(start: time(8), end: time(16))

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
      inWindow: true, entitled: true, door: nil, active: active, screenTime: true)
  }

  /// One day sleep, 08:00 to 16:00 on `date`, with a tap at 10:00 and one at 13:00.
  func daySleep(_ month: Int, _ dayOfMonth: Int) -> [Transition] {
    [
      line(date(2026, month, dayOfMonth, 8), .windowStart, active: [sleep]),
      line(date(2026, month, dayOfMonth, 10), .blockScreen, active: [sleep]),
      line(date(2026, month, dayOfMonth, 13), .blockScreen, active: [sleep]),
      line(date(2026, month, dayOfMonth, 16), .windowEnd, active: []),
    ]
  }

  var state: DuskState {
    var s = setUp()
    s.blocks = [sleepBlock(day)]
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.trial.purchased = true
    return s
  }

  /// At 1 am, the night before last's afternoon doesn't join last night (it used to: 4 taps, 11 h).
  @Test func afterMidnightLastNightIsItsOwn() throws {
    let log = daySleep(11, 17) + daySleep(11, 18)
    let home = HomeSnapshot(state: state, log: log, now: date(2026, 11, 19, 1), calendar: london)
    let last = try #require(home.lastNight)
    #expect(last.lockedMinutes == 8 * 60)
    #expect(last.putDown == "You closed a locked app 2 times")
  }

  /// And a night that didn't lock is still said at 1 am, though the one before ran past noon.
  @Test func afterMidnightAMissedNightIsSaid() {
    let log = daySleep(11, 17)
    #expect(MissedNight.check(state, log: log, now: date(2026, 11, 19, 1), calendar: london))
  }

  /// Bed 12:30 to 20:30 with an hour before it: the lock starts at 11:30, before the noon its
  /// night is keyed from, and is still one night with its start.
  @Test func aBufferBeforeNoonKeepsTheNightWhole() throws {
    let window = TimeWindow(start: time(12, 30), end: time(20, 30))
    let gap = Gap.growing(from: 60, to: 60)
    let log = [
      line(date(2026, 11, 17, 11, 30), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 15), .blockScreen, active: [sleep]),
      line(date(2026, 11, 17, 20, 30), .windowEnd, active: []),
    ]
    let night = try #require(
      NightFacts.ended(
        log: log, sleep: sleepBlock(window), gap: gap, since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 22), calendar: london
      ).last)
    #expect(night.night == date(2026, 11, 17, 0))
    #expect(night.blockStart == date(2026, 11, 17, 11, 30))
    #expect(night.locked == 9 * 3600)
    #expect(night.stops == 1)
  }

  /// The tally keys by bed, as the record does: the lock's start at 11:30 would say the 16th.
  @Test func theTallyKeysByBed() {
    var s = setUp()
    s.blocks = [sleepBlock(TimeWindow(start: time(12, 30), end: time(20, 30)))]
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.trial.purchased = true
    s.gap = .growing(from: 60, to: 60)
    run(&s, date(2026, 11, 17, 11, 45))
    run(&s, date(2026, 11, 17, 15))
    #expect(s.runtime.active[sleep] != nil)
    #expect(s.gap.tally.nights == [date(2026, 11, 17, 0)])
  }

  /// This week's dots count each day sleep once, with both its taps.
  @Test func thisWeeksBarsKeepTheDayWhole() throws {
    let log = daySleep(11, 17) + daySleep(11, 18)
    let home = HomeSnapshot(state: state, log: log, now: date(2026, 11, 18, 18), calendar: london)
    let bars = Dictionary(uniqueKeysWithValues: home.bars.map { ($0.key, $0.night) })
    #expect(bars[date(2026, 11, 16, 0)] == .stopped(2))
    #expect(bars[date(2026, 11, 17, 0)] == .stopped(2))
  }

  /// A tap on an app known only by its category goes to a block that keeps nothing open (D140);
  /// `TwoBlocksTests` has the rest of the category-only asks (D142).
  @Test func aCategoryTapPrefersABlockKeepingNothingOpen() {
    var s = setUp()
    s.blocks[0].categoryCount = 1
    s.blocks[0].keptOpen = Data([7])
    s.blocks[0].keptOpenCount = 1
    var study = studyBlock()
    study.categoryCount = 1
    study.schedule = .everyDay(TimeWindow(start: time(18), end: time(23, 30)))
    study.place = nil
    s.blocks.append(study)
    let now = date(2026, 11, 17, 23)
    run(&s, now)
    let naming = [s.blocks[0].id, study.id]
    #expect(PauseAsk(state: s, naming: naming, categoryOnly: true, now: now) == .block(study.id))
    #expect(
      PauseAsk(state: s, naming: [s.blocks[0].id], categoryOnly: true, now: now)
        == .block(s.blocks[0].id))
  }
}
