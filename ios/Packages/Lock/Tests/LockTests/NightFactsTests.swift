import Foundation
import Testing

@testable import Lock

/// One record per Sleep night, from the log (#51).
struct NightFactsTests {
  let sleep = BlockID("sleep")

  func line(
    _ at: Date, _ cause: ReconcileCause, active: [BlockID], home: Bool? = true,
    door: Door.Phase? = nil, entitled: Bool = true, screenTime: Bool? = true
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: home,
      inWindow: true, entitled: entitled, door: door, active: active, screenTime: screenTime)
  }

  var log: [Transition] {
    [
      line(date(2026, 11, 16, 21), .arrived, active: []),
      line(date(2026, 11, 16, 22, 30), .windowStart, active: [sleep]),
      line(date(2026, 11, 16, 23), .blockScreen, active: [sleep]),
      line(date(2026, 11, 16, 23, 10), .doorAsked, active: [sleep]),
      line(date(2026, 11, 16, 23, 12), .doorStart, active: [sleep], door: .open),
      line(date(2026, 11, 16, 23, 17), .doorEnd, active: [sleep]),
      line(date(2026, 11, 17, 0, 40), .blockScreen, active: [sleep]),
      line(date(2026, 11, 17, 7), .windowEnd, active: []),
      // The next night, away.
      line(date(2026, 11, 17, 22, 30), .windowStart, active: [], home: false),
    ]
  }

  func nights(now: Date) -> [LockNight] {
    LockNight.ended(
      log: log, sleep: sleepBlock(), since: date(2026, 11, 16, 12), now: now, calendar: london)
  }

  @Test func aBlockedNight() throws {
    let night = try #require(nights(now: date(2026, 11, 17, 9)).first)
    #expect(night.blockStart == date(2026, 11, 16, 22, 30))
    #expect(night.blockEnd == date(2026, 11, 17, 7))
    #expect(night.homeArrival == date(2026, 11, 16, 21))
    #expect(night.stops == 2 && night.doorAsks == 1)
    #expect(night.lastReach == date(2026, 11, 17, 0, 40))
    #expect(night.unlocksUsed == 1 && night.unlocksReturned == 0)
    #expect(!night.away && !night.paused && !night.screenTimeOff)
  }

  @Test func onlyEndedNightsAndAwayNamed() {
    #expect(nights(now: date(2026, 11, 17, 9)).count == 1)
    let both = nights(now: date(2026, 11, 18, 9))
    #expect(both.count == 2)
    #expect(both[1].away && !both[1].ran)
  }

  @Test func theLogKeepsEachNightOnce() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(
      "nights-\(UUID().uuidString).jsonl")
    let file = NightLog(url: url)
    #expect(file.record(nights(now: date(2026, 11, 18, 9)), calendar: london) == 2)
    #expect(file.record(nights(now: date(2026, 11, 18, 9)), calendar: london) == 0)
    #expect(file.lines().count == 2)
  }
}
