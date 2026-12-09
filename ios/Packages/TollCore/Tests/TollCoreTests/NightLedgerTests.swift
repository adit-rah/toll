import Foundation
import SleepModel
import Testing

@testable import TollCore

/// D143: Dusk's own record of each night, in the Keychain, brings Your sleep and the sky back after
/// a reinstall or on a new phone. Nothing from Health goes in it, and it never loses a night.
struct NightLedgerTests {
  let folder = FileManager.default.temporaryDirectory.appending(
    path: "ledger-\(UUID().uuidString)", directoryHint: .isDirectory)

  init() {
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  func log(_ name: String = "nights.jsonl") -> NightLog {
    NightLog(url: folder.appending(path: name))
  }

  /// A night of 16 to 18 November that ran 10 pm to 7:15 am, with reaches, taps and a pause.
  func facts(_ day: Int, ran: Bool = true) -> NightFacts {
    var facts = NightFacts(
      night: date(2026, 11, day, 0), plannedStart: date(2026, 11, day, 22),
      plannedEnd: date(2026, 11, day + 1, 7, 15), bed: date(2026, 11, day, 22, 30),
      wake: date(2026, 11, day + 1, 7), gap: 30,
      blockStart: ran ? date(2026, 11, day, 22) : nil,
      blockEnd: ran ? date(2026, 11, day + 1, 7, 15) : nil, away: !ran, paused: false,
      screenTimeOff: false, stops: 2, doorAsks: 1, lastReach: date(2026, 11, day, 23, 40),
      unlocksUsed: 1, unlocksReturned: 0, weekend: false)
    facts.locked = ran ? 8 * 3600 + 5 * 60 : 0
    facts.taps = [date(2026, 11, day, 23, 10), date(2026, 11, day, 23, 40)]
    return facts
  }

  func slept(_ day: Int) -> SleepNight {
    SleepNight(
      night: date(2026, 11, day, 0), onset: date(2026, 11, day, 23, 20),
      wake: date(2026, 11, day + 1, 6, 55), asleepMinutes: 455, awakeMinutes: 20, source: .watch)
  }

  func withoutSleep(_ nights: [PastNight]) -> [PastNight] {
    nights.map { night in
      var night = night
      night.slept = nil
      return night
    }
  }

  /// The old install's log, kept in the ledger as text, then deleted with the app.
  func ledger(of old: NightLog) -> String {
    NightLedger.encode(NightLedger.nights(fromLog: old.lines(), calendar: london), year: 2026)
  }

  @Test func aReinstallBringsBackWhatYourSleepAndTheSkyRead() throws {
    let old = log("old.jsonl")
    old.record([facts(16), facts(17, ran: false), facts(18)], calendar: london, model: stamp)
    old.correct(with: [slept(16)], calendar: london)
    let kept = try #require(NightLedger.decode(ledger(of: old), year: 2026))

    let fresh = log()
    let back = NightLedger.restorable(kept, log: fresh.lines(), setup: nil, calendar: london)
    #expect(fresh.restore(back, calendar: london) == 3)
    #expect(withoutSleep(fresh.past(calendar: london)) == withoutSleep(old.past(calendar: london)))
    #expect(fresh.past(calendar: london).filter(\.ran).count == 2)

    // Health's sleep comes back the way every night's does, by a correction.
    #expect(fresh.missingSleep(since: date(2026, 11, 1, 0), calendar: london).count == 3)
    #expect(fresh.correct(with: [slept(16)], calendar: london) == 1)
    #expect(fresh.past(calendar: london) == old.past(calendar: london))
  }

  @Test func nothingFromHealthGoesIntoTheLedger() throws {
    let night = log()
    night.record([facts(16)], calendar: london, model: stamp)
    let before = ledger(of: night)
    night.correct(with: [slept(16)], calendar: london)
    #expect(ledger(of: night) == before)
    #expect(before == "dusk-nights 1 2026\n1116 1 600 1155 485 1 3 700 670,700\n")
  }

  @Test func restoringTwiceAddsNothingAndTheLedgerDoesntChange() throws {
    let old = log("old.jsonl")
    old.record([facts(16), facts(18)], calendar: london, model: stamp)
    let text = ledger(of: old)
    let kept = try #require(NightLedger.decode(text, year: 2026))
    let fresh = log()
    fresh.restore(kept, calendar: london)
    #expect(fresh.restore(kept, calendar: london) == 0)
    #expect(fresh.lines().count == 2)
    let again = NightLedger.nights(fromLog: fresh.lines(), calendar: london)
    #expect(NightLedger.update(.text(text), year: 2026, with: again) == nil)
  }

  @Test func aNewPhoneKeepsItsOwnNightsAndTakesOnlyEarlierOnes() throws {
    // The old phone's 16th to 18th; the new one was set up on the 17th and recorded the 17th.
    let old = log("old.jsonl")
    old.record([facts(16), facts(17), facts(18)], calendar: london, model: stamp)
    let kept = try #require(NightLedger.decode(ledger(of: old), year: 2026))
    let fresh = log()
    fresh.record([facts(17, ran: false)], calendar: london, model: stamp)
    let back = NightLedger.restorable(
      kept, log: fresh.lines(), setup: date(2026, 11, 17, 15), calendar: london)
    #expect(back.map(\.key) == ["2026-11-16"])
    fresh.restore(back, calendar: london)
    #expect(fresh.past(calendar: london).map(\.ran) == [true, false])
    // Set up on the 17th before noon, the night of the 16th is still the old phone's.
    #expect(
      NightLedger.restorable(kept, log: [], setup: date(2026, 11, 17, 9), calendar: london)
        .map(\.key) == ["2026-11-16"])
  }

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
    let text = "dusk-nights 1 2026\n1116 1 600 1155 485 1 3 700 . later 7\n"
    let held = try #require(NightLedger.decode(text, year: 2026))
    #expect(held.first?.extra == ["later", "7"])
    let same = NightLedger.Night(
      key: "2026-11-16", ran: true, start: 600, end: 1155, locked: 485, pauses: 1, reaches: 3,
      lastReach: 700, taps: [])
    #expect(NightLedger.update(.text(text), year: 2026, with: [same]) == nil)
    let more = NightLedger.Night(key: "2026-11-17", ran: false)
    let written = try #require(NightLedger.update(.text(text), year: 2026, with: [more]))
    #expect(written.contains("1116 1 600 1155 485 1 3 700 . later 7\n"))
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

  @Test func healthIsReadBackOnceForTheNightsThatCameBack() throws {
    let fresh = log()
    let old = log("old.jsonl")
    old.record([facts(16), facts(18)], calendar: london, model: stamp)
    fresh.restore(try #require(NightLedger.decode(ledger(of: old), year: 2026)), calendar: london)
    fresh.record([facts(20)], calendar: london, model: stamp)
    let restored = fresh.restored(calendar: london)
    #expect(restored == .init(count: 2, earliestWithoutSleep: date(2026, 11, 16, 0)))
    let recent = date(2026, 11, 14, 0)
    let week = date(2026, 12, 1, 0)
    #expect(restored.readBack(recent: week, done: 0) == date(2026, 11, 16, 0))
    #expect(restored.readBack(recent: week, done: 2) == week)
    #expect(restored.readBack(recent: recent, done: 0) == recent)
    fresh.correct(with: [slept(16)], calendar: london)
    #expect(fresh.restored(calendar: london).earliestWithoutSleep == date(2026, 11, 18, 0))
  }

  @Test func neitherModelNorRecoveryTakesANightThatCameBack() throws {
    let night = log()
    night.record([facts(16)], calendar: london, model: stamp)
    let kept = NightLedger.Night(key: "2026-11-18", ran: true, start: 600, end: 1155)
    night.restore([kept], calendar: london)
    let restored = try #require(night.lines().last)
    #expect((try? JSONDecoder().decode(NightRecord.self, from: restored)) == nil)
    #expect(night.latestRecord()?["night"] as? String == "2026-11-16")
    #expect(night.buffers(calendar: london).last?.pausesBefore == nil)
  }

  /// What the ledger costs, for the privacy page and D143: a year of nights is about 13 KB, and
  /// can't pass 32 KB.
  @Test func aYearStaysSmall() {
    let first = date(2026, 1, 1, 0)
    let days = (0..<365).map { day in
      NightRecordLine.key(
        london.date(byAdding: .day, value: day, to: first) ?? first, calendar: london)
    }
    let usualYear = days.map { key in
      NightLedger.Night(
        key: key, ran: true, start: 615, end: 1155, locked: 520, pauses: 0, reaches: 2,
        lastReach: 690, taps: [650, 690])
    }
    let usual = NightLedger.encode(usualYear, year: 2026).utf8.count
    let worstYear = days.map { key in
      NightLedger.Night(
        key: key, ran: true, start: -1440, end: 2880, locked: 2880, pauses: 999, reaches: 999,
        lastReach: -1440,
        taps: Array(repeating: -1440, count: TollConfig.defaults.ledger.tapsPerNight))
    }
    let worst = NightLedger.encode(worstYear, year: 2026).utf8.count
    #expect(usual < 14_000)
    #expect(worst < 32_000)
  }
}
