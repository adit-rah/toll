import Foundation
import Testing

@testable import Lock

/// Every night record says which version of the lock wrote it, and a record without one still reads.
struct LockVersionTests {
  /// A night whose lock came on and went off under these versions.
  func night(from start: Int? = LockVersion.current, to end: Int? = LockVersion.current) throws
    -> LockNight
  {
    let lines = [
      Transition(
        at: date(2026, 11, 16, 22, 30), cause: .windowStart, blockOn: true, changed: true,
        home: true, inWindow: true, entitled: true, version: start),
      Transition(
        at: date(2026, 11, 17, 7), cause: .windowEnd, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: true, version: end),
    ]
    return try #require(
      LockNight.ended(
        log: lines, sleep: sleepBlock(), since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 9), calendar: london
      ).first)
  }

  @Test func aNightRecordSaysTheVersionOfTheLock() throws {
    let line = try #require(NightRecordLine.encode(try night(), calendar: london))
    #expect(NightRecordLine.lockVersion(line) == LockVersion.current)
    let record = try #require(try JSONSerialization.jsonObject(with: line) as? [String: Any])
    #expect(record["record"] as? Int == 3, "the line's own format stays")
  }

  /// The app was updated before the night was recorded, or while it was on: the version that locked it
  /// stays.
  @Test func anUpdateDoesntClaimANight() throws {
    for (start, end, said) in [(7, 8, 7), (nil, 8, nil), (nil, nil, nil)] as [(Int?, Int?, Int?)] {
      let line = try #require(
        NightRecordLine.encode(try night(from: start, to: end), calendar: london))
      #expect(NightRecordLine.lockVersion(line) == said)
    }
  }

  /// Every wake's line says which version woke.
  @Test func aWakeSaysItsVersion() {
    var state = setUp()
    #expect(
      run(&state, date(2026, 11, 17, 22, 30), .windowStart).log?.version == LockVersion.current)
  }

  /// What a host adds beside the lock's part never takes the version's place.
  @Test func aHostsFieldsLeaveItThere() throws {
    let line = try #require(
      NightRecordLine.encode(try night(), calendar: london, adding: ["policy": "fixed"]))
    #expect(NightRecordLine.lockVersion(line) == LockVersion.current)
  }

  @Test(arguments: [
    #"{"night":"2026-11-16"}"#,
    #"{"night":"2026-11-16","record":3,"rev":1,"dusk":{"by":"monitor","ran":true}}"#,
    #"{"night":"2026-11-16","dusk":{"lock_version":"one"}}"#,
    #"{"night":"2026-11-16","dusk":null}"#,
    "not a record",
  ])
  func aLineWithoutOneReadsAsNone(_ line: String) {
    #expect(NightRecordLine.lockVersion(Data(line.utf8)) == nil)
  }
}
