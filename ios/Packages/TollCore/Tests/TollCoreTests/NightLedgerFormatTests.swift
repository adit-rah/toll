import Foundation
import Testing

@testable import TollCore

/// D143: the ledger's text never loses a night, keeps what a newer build wrote, and stays small.
struct NightLedgerFormatTests {
  @Test func theLedgerNeverLosesANight() throws {
    let a = NightLedger.Night(key: "2026-11-16", ran: true, locked: 480)
    let b = NightLedger.Night(key: "2026-11-17", ran: false)
    let c = NightLedger.Night(key: "2026-11-18", ran: true, locked: 400)
    let held = NightLedger.encode([a, b], year: 2026)
    let added = try #require(NightLedger.update(.text(held), year: 2026, with: [c]))
    #expect(NightLedger.decode(added, year: 2026) == [a, b, c])
    // A log that has lost nights, or has none, writes nothing.
    #expect(NightLedger.update(.text(added), year: 2026, with: [a]) == nil)
    #expect(NightLedger.update(.text(added), year: 2026, with: []) == nil)
    #expect(NightLedger.update(.none, year: 2026, with: []) == nil)
    // Unknown, unreadable or from a newer build: never written over.
    #expect(NightLedger.update(.unknown, year: 2026, with: [c]) == nil)
    #expect(NightLedger.update(.unreadable, year: 2026, with: [c]) == nil)
    let newer = "dusk-nights 2 2026\n1116 1 600 1155 485 1 3 700 .\n"
    #expect(NightLedger.decode(newer, year: 2026) == nil)
    #expect(NightLedger.update(.text(newer), year: 2026, with: [c]) == nil)
    #expect(NightLedger.decode("dusk-nights 1 2026\n1116 1 six\n", year: 2026) == nil)
    #expect(NightLedger.decode(held, year: 2027) == nil)
    // Another year's nights go in their own item.
    let next = NightLedger.Night(key: "2027-01-02", ran: true)
    #expect(NightLedger.update(.text(held), year: 2026, with: [next]) == nil)
  }

  @Test func fieldsANewerBuildAddedAreKept() throws {
    // After `off` (D141) and the sleep model's five (D147).
    let text = "dusk-nights 1 2026\n1116 1 600 1155 485 1 3 700 . 0 630 1140 0 0 - later 7\n"
    let held = try #require(NightLedger.decode(text, year: 2026))
    #expect(held.first?.extra == ["later", "7"])
    let same = NightLedger.Night(
      key: "2026-11-16", ran: true, start: 600, end: 1155, locked: 485, pauses: 1, reaches: 3,
      lastReach: 700, taps: [])
    #expect(NightLedger.update(.text(text), year: 2026, with: [same]) == nil)
    let more = NightLedger.Night(key: "2026-11-17", ran: false)
    let written = try #require(NightLedger.update(.text(text), year: 2026, with: [more]))
    #expect(written.contains("1116 1 600 1155 485 1 3 700 . 0 630 1140 0 0 - later 7\n"))
  }

  @Test func twoCopiesOfANightKeepTheOneThatLockedLonger() {
    let ran = NightLedger.Night(key: "2026-11-16", ran: true, locked: 300)
    let longer = NightLedger.Night(key: "2026-11-16", ran: true, locked: 480)
    let didnt = NightLedger.Night(key: "2026-11-16", ran: false)
    #expect(NightLedger.merge([didnt], [ran]) == [ran])
    #expect(NightLedger.merge([ran], [didnt]) == [ran])
    #expect(NightLedger.merge([ran], [longer]) == [longer])
    #expect(NightLedger.merge([longer], [ran]) == [longer])
    #expect(
      NightLedger.nights(
        in: [
          .text(NightLedger.encode([ran], year: 2026)), .unknown, .unreadable,
          .text(NightLedger.encode([longer], year: 2026)),
        ], year: 2026) == [longer])
  }

  /// What the ledger costs, for the privacy page, D143 and D147: a year of nights is about 19 KB
  /// (53 bytes a night), and can't pass 40 KB.
  @Test func aYearStaysSmall() {
    let first = date(2026, 1, 1, 0)
    let days = (0..<365).map { day in
      NightRecordLine.key(
        london.date(byAdding: .day, value: day, to: first) ?? first, calendar: london)
    }
    let usualYear = days.map { key in
      NightLedger.Night(
        key: key, ran: true, start: 615, end: 1155, locked: 520, pauses: 0, reaches: 2,
        lastReach: 690, taps: [650, 690], bed: 630, wake: 1140, offset: 0, away: false)
    }
    let usual = NightLedger.encode(usualYear, year: 2026).utf8.count
    let worstYear = days.map { key in
      NightLedger.Night(
        key: key, ran: true, start: -1440, end: 2880, locked: 2880, pauses: 999, reaches: 999,
        lastReach: -1440,
        taps: Array(repeating: -1440, count: TollConfig.defaults.ledger.tapsPerNight), off: true,
        bed: -1440, wake: 2880, offset: -720, away: true,
        home: TollConfig.defaults.ledger.homeBeforeBedCap)
    }
    let worst = NightLedger.encode(worstYear, year: 2026).utf8.count
    #expect(usual < 20_000)
    #expect(worst < 42_000)
  }
}
