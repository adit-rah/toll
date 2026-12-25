import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D141 in D143's ledger: a night Dusk was off for is kept as off, in a field added at the line's
/// end, and comes back as Off after a reinstall, not as a night that didn't lock.
struct LedgerOffTests {
  @Test func offIsTheTenthFieldAndALineWithoutItIsOn() throws {
    let off = NightLedger.Night(key: "2026-11-17", ran: false, off: true)
    let ran = NightLedger.Night(key: "2026-11-16", ran: true, locked: 480)
    let text = NightLedger.encode([ran, off], year: 2026)
    #expect(text.contains("1117 0 - - - - - - - 1\n"))
    #expect(text.contains("1116 1 - - 480 - - - - 0\n"))
    #expect(NightLedger.decode(text, year: 2026) == [ran, off])
    // The first build's lines, nine fields: on.
    let first = "dusk-nights 1 2026\n1117 0 - - - - - - -\n"
    #expect(NightLedger.decode(first, year: 2026)?.first?.off == false)
    // Anything else there is a line out of shape: never written over.
    #expect(NightLedger.decode("dusk-nights 1 2026\n1117 0 - - - - - - - yes\n", year: 2026) == nil)
  }

  /// The first build keeps the field it doesn't know, so a downgrade and back loses nothing.
  @Test func anOlderReaderKeepsIt() throws {
    let text = NightLedger.encode(
      [NightLedger.Night(key: "2026-11-17", ran: false, off: true)], year: 2026)
    let fields = try #require(text.split(separator: "\n").last?.split(separator: " "))
    #expect(fields.count == 10)
    #expect(fields.last == "1")
  }

  /// From the night log to the ledger and back after a reinstall: Off, `dusk.paused`, not missed.
  @Test func aRestoredOffNightComesBackOff() throws {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 9)
    state.trial.start = date(2026, 11, 16, 9)
    state.trial.purchased = true
    run(&state, date(2026, 11, 17, 12))
    _ = apply(.turnOff(.tonight), &state, date(2026, 11, 17, 12))
    run(&state, date(2026, 11, 18, 9))
    let sleep = try #require(state.sleepBlock)
    let nights = NightFacts.ended(
      log: [], sleep: sleep, since: state.setupFinishedAt, now: date(2026, 11, 18, 9),
      calendar: london, off: state.offs)
    let facts = try #require(nights.last)
    #expect(facts.paused)
    let line = try #require(NightRecordLine.encode(facts, calendar: london, model: stamp))
    let past = try #require(NightRecordLine.past(line, calendar: london))
    #expect(past.off)
    let kept = NightLedger.Night(past, calendar: london, taps: 8)
    #expect(kept.off)
    let text = NightLedger.encode([kept], year: 2026)
    let back = try #require(NightLedger.decode(text, year: 2026)?.first)
    let restored = try #require(NightRecordLine.restored(back, calendar: london))
    let object = try JSONSerialization.jsonObject(with: restored)
    let record = try #require(object as? [String: Any])
    #expect((record["dusk"] as? [String: Any])?["paused"] as? Bool == true)
    let again = try #require(NightRecordLine.past(restored, calendar: london))
    #expect(again.off)
    #expect(again.restored)
    #expect(!again.ran)
  }

  /// A night that ran is never kept as off.
  @Test func aNightThatRanIsntOff() throws {
    let ran = PastNight(night: date(2026, 11, 16, 0), ran: true, locked: 3600)
    #expect(!NightLedger.Night(ran, calendar: london, taps: 8).off)
  }
}
