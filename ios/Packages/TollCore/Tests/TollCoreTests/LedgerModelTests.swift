import Foundation
import SleepModel
import Testing

@testable import TollCore

/// D147: the ledger keeps what the sleep model reads, all of it Dusk's own, so after a reinstall
/// the restored nights, once Health's sleep is read back, teach the model what the originals did.
struct LedgerModelTests {
  let folder = FileManager.default.temporaryDirectory.appending(
    path: "ledger-model-\(UUID().uuidString)", directoryHint: .isDirectory)

  init() {
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  func log(_ name: String) -> NightLog { NightLog(url: folder.appending(path: name)) }

  /// Ten nights from the 2nd: held 30 min early on some, home late on some, away on one.
  func facts(_ day: Int) -> NightFacts {
    let away = day == 7
    var facts = NightFacts(
      night: date(2026, 11, day, 0), plannedStart: date(2026, 11, day, 22),
      plannedEnd: date(2026, 11, day + 1, 7, 15), bed: date(2026, 11, day, 22, 30),
      wake: date(2026, 11, day + 1, 7), gap: 30,
      blockStart: away ? nil : date(2026, 11, day, 22),
      blockEnd: away ? nil : date(2026, 11, day + 1, 7, 15), away: away, paused: false,
      screenTimeOff: false, stops: 1, doorAsks: 0, lastReach: nil, unlocksUsed: 0,
      unlocksReturned: 0,
      weekend: [6, 7].contains(london.component(.weekday, from: date(2026, 11, day, 22, 30))))
    facts.locked = away ? 0 : 8 * 3600
    if day.isMultiple(of: 2) {
      facts.hold = Timing.Hold(start: "2026-11-02", offset: -30, prob: 0.4, settled: false)
    }
    // Home 20 minutes before bed (late), five hours before (not), or not recorded.
    switch day % 3 {
    case 0: facts.homeArrival = date(2026, 11, day, 22, 10)
    case 1: facts.homeArrival = date(2026, 11, day, 17, 30)
    default: break
    }
    return facts
  }

  func slept(_ day: Int) -> SleepNight {
    SleepNight(
      night: date(2026, 11, day, 0), onset: date(2026, 11, day, 23, day),
      wake: date(2026, 11, day + 1, 6, 50), asleepMinutes: 440, awakeMinutes: 20, source: .watch)
  }

  /// The old install, corrected with Health; the same nights restored from its ledger on a fresh
  /// install, corrected with the same Health.
  func pair() throws -> (old: NightLog, fresh: NightLog) {
    let old = log("old.jsonl")
    let days = Array(2...11)
    old.record(days.map(facts), calendar: london, model: stamp)
    old.correct(with: days.map(slept), calendar: london)
    let text = NightLedger.encode(
      NightLedger.nights(fromLog: old.lines(), calendar: london), year: 2026)
    let kept = try #require(NightLedger.decode(text, year: 2026))
    let fresh = log("fresh.jsonl")
    fresh.restore(
      NightLedger.restorable(kept, log: [], now: date(2026, 11, 20, 20), calendar: london),
      calendar: london)
    fresh.correct(with: days.map(slept), calendar: london)
    return (old, fresh)
  }

  @Test func restoredNightsTeachTheModelWhatTheOriginalsDid() throws {
    let (old, fresh) = try pair()
    let original = ModelCache.current(old.lines())
    let restored = ModelCache.current(fresh.lines())
    #expect(restored.count == 10)
    #expect(restored.allSatisfy { $0.policy == NightRecordLine.restoredPolicy })
    let artifact = ModelArtifact.bundled()
    #expect(
      SleepModel(artifact: artifact, nights: restored).state
        == SleepModel(artifact: artifact, nights: original).state)
    // Night by night, the model reads the same: the offset, home late, the weekend, away.
    for (a, b) in zip(original, restored) {
      #expect(a.features(artifact) == b.features(artifact))
    }
    #expect(SleepModel(artifact: artifact, nights: restored).state.nights > 0)
  }

  @Test func theLedgerKeepsOnlyWhetherHomeWasCloseToBed() throws {
    let (old, _) = try pair()
    let nights = NightLedger.nights(fromLog: old.lines(), calendar: london)
    // 5 hours before bed is kept as the cap, 20 minutes as 20, none as none.
    #expect(nights.first { $0.key == "2026-11-04" }?.home == 180)
    #expect(nights.first { $0.key == "2026-11-03" }?.home == 20)
    #expect(nights.first { $0.key == "2026-11-02" }?.home == nil)
    #expect(nights.first { $0.key == "2026-11-02" }?.offset == -30)
    #expect(nights.first { $0.key == "2026-11-07" }?.away == true)
    #expect(
      nights.first { $0.key == "2026-11-02" }.map { ($0.bed, $0.wake) } ?? (nil, nil) == (630, 1140)
    )
  }

  @Test func nothingFromHealthGoesIntoTheModelsFieldsEither() throws {
    let old = log("old.jsonl")
    old.record([facts(2)], calendar: london, model: stamp)
    let before = NightLedger.nights(fromLog: old.lines(), calendar: london)
    old.correct(with: [slept(2)], calendar: london)
    #expect(NightLedger.nights(fromLog: old.lines(), calendar: london) == before)
  }

  @Test func aNightFromAnOlderLedgerComesBackWithoutTheModel() throws {
    let older = NightLedger.Night(key: "2026-11-02", ran: true, start: 600, end: 1155, locked: 480)
    let line = try #require(NightRecordLine.restored(older, calendar: london))
    #expect((try? JSONDecoder().decode(NightRecord.self, from: line)) == nil)
    let past = try #require(NightRecordLine.past(line, calendar: london))
    #expect(!past.planned && past.restored)
    // With them, it's a record, and still not this phone's own.
    var kept = older
    (kept.bed, kept.wake, kept.offset, kept.away) = (630, 1140, 0, false)
    let full = try #require(NightRecordLine.restored(kept, calendar: london))
    #expect((try? JSONDecoder().decode(NightRecord.self, from: full)) != nil)
    let again = try #require(NightRecordLine.past(full, calendar: london))
    #expect(again.planned && again.restored)
    let restoredLog = log("restored.jsonl")
    restoredLog.restore([kept], calendar: london)
    #expect(restoredLog.latestRecord() == nil)
  }

  @Test func restoringAndKeepingAgainChangesNothing() throws {
    let (old, fresh) = try pair()
    let text = NightLedger.encode(
      NightLedger.nights(fromLog: old.lines(), calendar: london), year: 2026)
    let again = NightLedger.nights(fromLog: fresh.lines(), calendar: london)
    #expect(NightLedger.update(.text(text), year: 2026, with: again) == nil)
  }
}
