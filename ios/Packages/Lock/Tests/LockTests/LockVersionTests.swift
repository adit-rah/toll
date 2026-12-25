import Foundation
import Testing

@testable import Lock

/// Every night record says which version of the lock wrote it, and a record without one still reads.
struct LockVersionTests {
  var night: LockNight {
    get throws {
      try #require(
        LockNight.ended(
          log: [], sleep: sleepBlock(), since: date(2026, 11, 16, 12),
          now: date(2026, 11, 17, 9), calendar: london
        ).first)
    }
  }

  @Test func aNightRecordSaysTheVersionOfTheLock() throws {
    let line = try #require(NightRecordLine.encode(try night, calendar: london))
    #expect(NightRecordLine.lockVersion(line) == LockVersion.current)
    let record = try #require(try JSONSerialization.jsonObject(with: line) as? [String: Any])
    #expect(record["record"] as? Int == 3, "the line's own format stays")
  }

  /// What a host adds beside the lock's part never takes the version's place.
  @Test func aHostsFieldsLeaveItThere() throws {
    let line = try #require(
      NightRecordLine.encode(try night, calendar: london, adding: ["policy": "fixed"]))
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
