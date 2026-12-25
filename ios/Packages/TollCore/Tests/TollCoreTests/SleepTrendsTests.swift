import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Your sleep's measures (#87): the person's first nights against the last judged week, a change
/// said only when it clears a floor and their own noise and held until the next Monday noon (#165),
/// nothing said with too few nights, and Dusk's own stand-ins without Health's sleep.
struct SleepTrendsTests {

  /// A night in November that ran: asleep `onset` minutes after 11 pm for `asleep` minutes, or no
  /// Health sleep; with its reaches, last reach and pauses.
  func night(
    _ day: Int, onset: Int? = nil, asleep: Int = 450, reaches: Int = 0, reach: Int? = nil,
    pauses: Int = 0, ran: Bool = true
  ) -> PastNight {
    let eleven = date(2026, 11, day, 23)
    return PastNight(
      night: date(2026, 11, day, 0), ran: ran,
      slept: onset.map {
        PastNight.Slept(
          onset: eleven.addingTimeInterval(Double($0) * 60),
          wake: eleven.addingTimeInterval(Double($0 + asleep) * 60), minutes: asleep)
      },
      lastReach: reach.map { eleven.addingTimeInterval(Double($0) * 60) }, reaches: reaches,
      pauses: pauses)
  }

  /// Tuesday morning, after Monday the 30th's night: the last seven are the 24th to the 30th, and
  /// the judged week is Monday the 23rd's.
  let morning = date(2026, 12, 1, 9)

  /// A record corrected with Health's sleep reads back with it, and with Dusk's own signals.
  @Test func aRecordReadsBackWithSleepAndReaches() throws {
    let facts = NightFacts(
      lock: LockNight(
        night: date(2026, 11, 16, 0), plannedStart: date(2026, 11, 16, 22),
        plannedEnd: date(2026, 11, 17, 7, 15), bed: date(2026, 11, 16, 22, 30),
        wake: date(2026, 11, 17, 7), blockStart: date(2026, 11, 16, 22),
        blockEnd: date(2026, 11, 17, 7, 15), away: false, paused: false, screenTimeOff: false,
        stops: 2, doorAsks: 1, lastReach: date(2026, 11, 16, 23, 40), unlocksUsed: 1,
        unlocksReturned: 0, weekend: false),
      gap: 30)
    let line = try #require(NightRecordLine.encode(facts, calendar: london, model: stamp))
    let slept = SleepNight(
      night: date(2026, 11, 16, 0), onset: date(2026, 11, 16, 23, 20),
      wake: date(2026, 11, 17, 6, 55), asleepMinutes: 455, awakeMinutes: 20, source: .watch)
    let corrected = try #require(NightRecordLine.corrected(line, with: slept, calendar: london))
    let past = try #require(NightRecordLine.past(corrected, calendar: london))
    #expect(past.slept == .init(onset: slept.onset, wake: slept.wake, minutes: 455))
    #expect(past.lastReach == date(2026, 11, 16, 23, 40))
    #expect(past.reaches == 3)
    #expect(past.pauses == 1)
    #expect(NightRecordLine.past(line, calendar: london)?.slept == nil)
  }
}
