import Foundation
import SleepModel
import Testing

@testable import Lock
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
      lock: LockNight(
        night: date(2026, 11, day, 0), plannedStart: date(2026, 11, day, 22),
        plannedEnd: date(2026, 11, day + 1, 7, 15), bed: date(2026, 11, day, 22, 30),
        wake: date(2026, 11, day + 1, 7),
        blockStart: ran ? date(2026, 11, day, 22) : nil,
        blockEnd: ran ? date(2026, 11, day + 1, 7, 15) : nil, away: !ran, paused: false,
        screenTimeOff: false, stops: 2, doorAsks: 1, lastReach: date(2026, 11, day, 23, 40),
        unlocksUsed: 1, unlocksReturned: 0, weekend: false),
      gap: 30)
    facts.locked = ran ? 8 * 3600 + 5 * 60 : 0
    facts.taps = [date(2026, 11, day, 23, 10), date(2026, 11, day, 23, 40)]
    return facts
  }

  func slept(_ day: Int) -> SleepNight {
    SleepNight(
      night: date(2026, 11, day, 0), onset: date(2026, 11, day, 23, 20),
      wake: date(2026, 11, day + 1, 6, 55), asleepMinutes: 455, awakeMinutes: 20, source: .watch)
  }

  /// The nights as read, with or without Health's sleep, the mark of a restored night left out.
  func asRead(_ nights: [PastNight], sleep: Bool = false) -> [PastNight] {
    nights.map { night in
      var night = night
      if !sleep { night.slept = nil }
      night.restored = false
      return night
    }
  }

  /// The evening of the 20th: every night of the 16th to 18th has ended.
  let now = date(2026, 11, 20, 20)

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
    let back = NightLedger.restorable(kept, log: fresh.lines(), now: now, calendar: london)
    #expect(fresh.restore(back, calendar: london) == 3)
    #expect(asRead(fresh.past(calendar: london)) == asRead(old.past(calendar: london)))
    #expect(fresh.past(calendar: london).allSatisfy { $0.restored })
    #expect(fresh.past(calendar: london).filter(\.ran).count == 2)

    // Health's sleep comes back the way every night's does, by a correction.
    #expect(fresh.missingSleep(since: date(2026, 11, 1, 0), calendar: london).count == 3)
    #expect(fresh.correct(with: [slept(16)], calendar: london) == 1)
    #expect(
      asRead(fresh.past(calendar: london), sleep: true)
        == asRead(old.past(calendar: london), sleep: true))
  }

  @Test func aPhoneRestoredFromABackupGetsItsNightsBackThoughItsSetupIsOld() throws {
    // D131: the backup keeps the state, setup included, but not the night log.
    let old = log("old.jsonl")
    old.record([facts(16), facts(17), facts(18)], calendar: london, model: stamp)
    let kept = try #require(NightLedger.decode(ledger(of: old), year: 2026))
    let restored = log()
    #expect(
      NightLedger.restorable(kept, log: restored.lines(), now: now, calendar: london).count == 3)
    // Its own transition log, also in the backup, brought the 18th back first: only earlier ones.
    restored.record([facts(18)], calendar: london, model: stamp)
    #expect(
      NightLedger.restorable(kept, log: restored.lines(), now: now, calendar: london).map(\.key)
        == ["2026-11-16", "2026-11-17"])
    // Tonight's night isn't brought back while it can still be this phone's own.
    let tonight = NightLedger.Night(key: "2026-11-20", ran: true)
    #expect(NightLedger.restorable([tonight], log: [], now: now, calendar: london).isEmpty)
  }

  @Test func nothingFromHealthGoesIntoTheLedger() throws {
    let night = log()
    night.record([facts(16)], calendar: london, model: stamp)
    let before = ledger(of: night)
    night.correct(with: [slept(16)], calendar: london)
    #expect(ledger(of: night) == before)
    #expect(before == "dusk-nights 1 2026\n1116 1 600 1155 485 1 3 700 670,700 0\n")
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
    // The old phone's 16th to 18th; the new one recorded the 17th before the item arrived.
    let old = log("old.jsonl")
    old.record([facts(16), facts(17), facts(18)], calendar: london, model: stamp)
    let kept = try #require(NightLedger.decode(ledger(of: old), year: 2026))
    let fresh = log()
    fresh.record([facts(17, ran: false)], calendar: london, model: stamp)
    let back = NightLedger.restorable(kept, log: fresh.lines(), now: now, calendar: london)
    #expect(back.map(\.key) == ["2026-11-16"])
    fresh.restore(back, calendar: london)
    #expect(fresh.past(calendar: london).map(\.ran) == [true, false])
    #expect(fresh.past(calendar: london).map(\.restored) == [true, false])
  }

  @Test func aNewPhoneWaitsBeforeMakingTheICloudCopy() {
    // Two days after its own first night, not counting nights brought back.
    let fresh = log()
    #expect(!NightLedger.mayShare(log: fresh.lines(), now: now, calendar: london))
    fresh.restore([NightLedger.Night(key: "2026-11-01", ran: true)], calendar: london)
    #expect(!NightLedger.mayShare(log: fresh.lines(), now: now, calendar: london))
    fresh.record([facts(19)], calendar: london, model: stamp)
    #expect(!NightLedger.mayShare(log: fresh.lines(), now: now, calendar: london))
    #expect(NightLedger.mayShare(log: fresh.lines(), now: date(2026, 11, 21, 0), calendar: london))
    // A missing item is made only when allowed; one that's there always takes the new nights.
    let night = NightLedger.Night(key: "2026-11-19", ran: true)
    #expect(NightLedger.update(.none, year: 2026, with: [night], create: false) == nil)
    #expect(NightLedger.update(.none, year: 2026, with: [night], create: true) != nil)
    let held = NightLedger.encode([NightLedger.Night(key: "2026-11-01", ran: true)], year: 2026)
    #expect(NightLedger.update(.text(held), year: 2026, with: [night], create: false) != nil)
  }

  @Test func otherCalendarsKeepGregorianYearsAndTheirOwnNightKeys() throws {
    for identifier in [Calendar.Identifier.japanese, .buddhist] {
      var calendar = Calendar(identifier: identifier)
      calendar.timeZone = london.timeZone
      let old = log("old-\(identifier).jsonl")
      old.record([facts(16), facts(18)], calendar: calendar, model: stamp)
      let nights = NightLedger.nights(fromLog: old.lines(), calendar: calendar)
      #expect(nights.map(\.key) == ["2026-11-16", "2026-11-18"])
      #expect(NightLedger.year(now, calendar: calendar) == 2026)
      let text = try #require(NightLedger.update(.none, year: 2026, with: nights))
      let fresh = log("fresh-\(identifier).jsonl")
      let kept = try #require(NightLedger.decode(text, year: 2026))
      let back = NightLedger.restorable(kept, log: fresh.lines(), now: now, calendar: calendar)
      #expect(fresh.restore(back, calendar: calendar) == 2)
      #expect(asRead(fresh.past(calendar: calendar)) == asRead(old.past(calendar: calendar)))
      // The log's keys follow the phone's calendar, as its own records do.
      #expect(
        Set(fresh.lines().compactMap { NightLog.fields($0)?.night })
          == Set(old.lines().compactMap { NightLog.fields($0)?.night }))
      #expect(fresh.restore(kept, calendar: calendar) == 0)
    }
  }

  @Test func readingHealthBackIsKeptBesideTheNightLog() {
    let mark = LedgerReadBack(url: folder.appending(path: "ledger-readback.txt"))
    #expect(mark.done == 0)
    mark.set(12)
    #expect(mark.done == 12)
  }

  @Test func nightsBroughtBackArentThisPhonesFirstNorTheModelsSleep() throws {
    let night = log()
    night.restore(
      (1...10).map { NightLedger.Night(key: String(format: "2026-11-%02d", $0), ran: true) },
      calendar: london)
    night.correct(
      with: (1...10).map { day in
        SleepNight(
          night: date(2026, 11, day, 0), onset: date(2026, 11, day, 23),
          wake: date(2026, 11, day + 1, 7), asleepMinutes: 460, awakeMinutes: 20, source: .watch)
      }, calendar: london)
    let history = night.past(calendar: london)
    #expect(history.count == 10 && history.allSatisfy { $0.restored && $0.slept != nil })
    #expect(!TimingRules.hasSleep(history, now: date(2026, 11, 12, 12), calendar: london))
    var own = history
    for index in own.indices { own[index].restored = false }
    #expect(TimingRules.hasSleep(own, now: date(2026, 11, 12, 12), calendar: london))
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

}
