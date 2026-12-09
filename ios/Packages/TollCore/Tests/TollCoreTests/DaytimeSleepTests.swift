import Foundation
import Testing

@testable import TollCore

/// D140: someone who sleeps in the day, 08:00 to 16:00. The lock holds noon, which keys nights,
/// so it used to count as two nights: its afternoon went to the next one. Now it's one night in
/// last night's card, the night record and the buffers' week, and Health's sleep keys with it.
struct DaytimeSleepTests {
  let sleep = BlockID("sleep")
  let day = TimeWindow(start: time(8), end: time(16))
  func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
      inWindow: true, entitled: true, door: nil, active: active, screenTime: true)
  }

  /// The 17th's day sleep, keyed the 16th (it starts before noon), with a tap either side of
  /// noon, then the 18th's start.
  var log: [Transition] {
    [
      line(date(2026, 11, 17, 8), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 10), .blockScreen, active: [sleep]),
      line(date(2026, 11, 17, 13), .blockScreen, active: [sleep]),
      line(date(2026, 11, 17, 16), .windowEnd, active: []),
      line(date(2026, 11, 17, 16, 1), .sweepStart, active: []),
      line(date(2026, 11, 18, 8), .windowStart, active: [sleep]),
    ]
  }

  var state: DuskState {
    var s = setUp()
    s.blocks = [sleepBlock(day)]
    s.setupFinishedAt = date(2026, 11, 10, 12)
    return s
  }

  @Test func theNightRecordIsOneNight() throws {
    let nights = NightFacts.ended(
      log: log, sleep: sleepBlock(day), since: date(2026, 11, 16, 12),
      now: date(2026, 11, 17, 18), calendar: london)
    let night = try #require(nights.only)
    #expect(night.night == date(2026, 11, 16, 0))
    #expect(night.blockStart == date(2026, 11, 17, 8))
    #expect(night.blockEnd == date(2026, 11, 17, 16))
    #expect(night.stops == 2)
    #expect(night.locked == 8 * 3600)
  }

  @Test func lastNightsCardHoldsTheWholeNightAndStaysAfterIt() throws {
    let after = HomeSnapshot(state: state, log: log, now: date(2026, 11, 17, 18), calendar: london)
    let last = try #require(after.lastNight)
    #expect(last.ran == [.init(start: 0, end: 1)])
    #expect(last.lockedMinutes == 8 * 60)
    #expect(plain(last.headline) == "Apps locked from 8:00 am to 4:00 pm")
    #expect(last.putDown == "You chose sleep over a locked app 2 times")
    // Its row floats for as long after its end as a 7 am wake's does until noon.
    #expect(after.lastNightCard)
    let evening = HomeSnapshot(
      state: state, log: log, now: date(2026, 11, 17, 21, 30), calendar: london)
    #expect(!evening.lastNightCard)
    #expect(evening.lastNight != nil)
  }

  @Test func aNightThatEndsInTheMorningKeepsNoon() {
    var facts = TonightBand.Facts()
    facts.lastNight = true
    facts.lastNightEnded = date(2026, 11, 17, 7)
    let morning = TonightBand(facts, now: date(2026, 11, 17, 11, 59), calendar: london)
    let noon = TonightBand(facts, now: date(2026, 11, 17, 12), calendar: london)
    #expect(morning.items.contains(.lastNight))
    #expect(!noon.items.contains(.lastNight))
  }

  @Test func theBuffersWeekCountsItOnce() {
    var s = state
    s.trial.purchased = true
    run(&s, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 13))
    #expect(s.runtime.active[sleep] != nil)
    #expect(s.gap.tally.nights == [date(2026, 11, 16, 0)])
    #expect(s.after.tally.nights == [date(2026, 11, 16, 0)])
  }

  @Test func healthsSleepIsOneNightWithItsBed() throws {
    func asleep(_ from: Date, _ to: Date) -> SleepSample {
      SleepSample(start: from, end: to, kind: .asleep, source: .watch, sourceID: "watch")
    }
    let samples = [
      asleep(date(2026, 11, 17, 8, 10), date(2026, 11, 17, 11, 50)),
      asleep(date(2026, 11, 17, 12, 20), date(2026, 11, 17, 15, 40)),
    ]
    let night = try #require(
      SleepNight.from(samples, calendar: london, sleep: .everyDay(day)).only)
    #expect(night.night == date(2026, 11, 16, 0))
    #expect(night.onset == date(2026, 11, 17, 8, 10))
    #expect(night.wake == date(2026, 11, 17, 15, 40))
    #expect(night.asleepMinutes == 220 + 200)
    // Without the night's hours the afternoon was a nap of the next night's.
    #expect(SleepNight.from(samples, calendar: london).count == 2)
  }

  /// A night that doesn't hold noon keys every line exactly as before.
  @Test func anEveningNightKeysAsBefore() {
    let plans = NightPlan.all(
      sleep: sleepBlock(), gap: Gap(), after: Gap(), timing: Timing(),
      since: date(2026, 11, 16, 12), now: date(2026, 11, 19, 12), calendar: london)
    let keys = NightKeys(plans, calendar: london, sweep: TollConfig.defaults.sweep.reach)
    #expect(keys.held.isEmpty)
    for hour in stride(from: 0, to: 72, by: 1) {
      let at = date(2026, 11, 16, 12).addingTimeInterval(TimeInterval(hour * 3600))
      #expect(keys.key(at) == nightKey(at, london))
    }
  }
}

extension Array {
  fileprivate var only: Element? { count == 1 ? first : nil }
}
