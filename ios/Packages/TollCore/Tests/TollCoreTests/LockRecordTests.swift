import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// #313: the record over the last 30 nights, what it says, and what older records can say.
struct LockRecordTests {
  func past(_ outcomes: [LockOutcome]) -> [PastNight] {
    outcomes.enumerated().compactMap { index, outcome in
      london.date(byAdding: .day, value: index - outcomes.count, to: date(2026, 12, 20, 0)).map {
        var night = PastNight(night: $0, ran: outcome == .onTime || outcome == .late)
        night.outcome = outcome
        return night
      }
    }
  }

  func record(_ outcomes: [LockOutcome]) -> LockRecord? {
    LockRecord(nights: past(outcomes), now: date(2026, 12, 20, 9), calendar: london)
  }

  @Test func everyNightOnTime() throws {
    let full = try #require(record(Array(repeating: .onTime, count: 40)))
    #expect(full.value == "30 of 30")
    #expect(full.detail == "Nights apps were due to lock, last 30 nights")
    #expect(full.lines.isEmpty)
  }

  @Test func whatWentWrongIsAlwaysSaid() throws {
    let some = try #require(
      record([.onTime, .late, .late, .missed, .notDue, .unknown, .onTime]))
    #expect(some.value == "2 of 5")
    #expect(
      some.lines == ["1 night didn't lock", "2 nights locked late", "Dusk can't tell for 1 night"])
    #expect(some.span == 7)
    #expect(
      some.spoken
        == "Locked on time: 2 of 5. Nights apps were due to lock, last 7 nights. "
        + "1 night didn't lock. 2 nights locked late. Dusk can't tell for 1 night.")
  }

  @Test func nothingDueNothingShown() {
    #expect(record([]) == nil)
    #expect(record([.notDue, .unknown]) == nil)
  }

  func facts(start: Date?, away: Bool = false, arrival: Date? = nil) -> NightFacts {
    var facts = NightFacts(
      lock: LockNight(
        night: date(2026, 11, 16, 0), plannedStart: date(2026, 11, 16, 22),
        plannedEnd: date(2026, 11, 17, 7), bed: date(2026, 11, 16, 22, 30),
        wake: date(2026, 11, 17, 7), blockStart: start, away: away, paused: false,
        screenTimeOff: false, stops: 0, doorAsks: 0, unlocksUsed: 0, unlocksReturned: 0,
        weekend: false),
      gap: 30)
    facts.homeArrival = arrival
    return facts
  }

  /// The record as an earlier build wrote it: no outcome.
  func older(_ facts: NightFacts) throws -> LockOutcome {
    let line = try #require(NightRecordLine.encode(facts, calendar: london, model: stamp))
    var record = try #require(JSONSerialization.jsonObject(with: line) as? [String: Any])
    var dusk = try #require(record["dusk"] as? [String: Any])
    dusk["outcome"] = nil
    record["dusk"] = dusk
    let data = try JSONSerialization.data(withJSONObject: record)
    return try #require(NightRecordLine.past(data, calendar: london)).outcome
  }

  @Test func theOutcomeIsKept() throws {
    for outcome in LockOutcome.allCases {
      var night = facts(start: date(2026, 11, 16, 22))
      night.outcome = outcome
      let line = try #require(NightRecordLine.encode(night, calendar: london, model: stamp))
      #expect(NightRecordLine.past(line, calendar: london)?.outcome == outcome)
    }
  }

  @Test func olderRecordsSayOnlyWhatTheyKnow() throws {
    #expect(try older(facts(start: date(2026, 11, 16, 22, 4))) == .onTime)
    #expect(try older(facts(start: date(2026, 11, 16, 23))) == .unknown)
    #expect(
      try older(facts(start: date(2026, 11, 16, 23), arrival: date(2026, 11, 16, 22, 55)))
        == .onTime)
    #expect(try older(facts(start: nil)) == .unknown)
    #expect(try older(facts(start: nil, away: true)) == .notDue)
  }
}
