import Foundation
import Testing

@testable import Lock

/// A night's record names the version of the lock that ran that night, not the one that wrote the
/// record: an update between the two must not count an old night for the new version.
struct BreakerTests {
  /// A night the lock ran before it had a version, still in the log when the app is updated. The
  /// app then records every night the log holds.
  @Test func aNightFromBeforeTheVersionDoesntClaimOne() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let log = TransitionLog(url: folder.appending(path: "transitions.jsonl"))
    // As the build before this one wrote them.
    let lines = [
      #"{"active":["sleep"],"at":"2026-11-16T22:30:00Z","blockOn":true,"cause":"windowStart","changed":true,"entitled":true,"home":true,"inWindow":true}"#,
      #"{"active":[],"at":"2026-11-17T07:00:00Z","blockOn":false,"cause":"windowEnd","changed":true,"entitled":true,"home":true,"inWindow":false}"#,
    ]
    try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: log.url)
    #expect(log.read().count == 2)
    let nights = NightLog(url: folder.appending(path: "nights.jsonl"))
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 12)
    let keeper = NightKeeper(transitions: log, nights: nights)
    #expect(keeper.keep(state, now: date(2026, 11, 17, 9), calendar: london) == 1)
    let line = try #require(nights.lines().first)
    #expect(NightRecordLine.lockVersion(line) == nil)
  }

  /// What a host adds may not replace the lock's own part of the record, its version included.
  @Test func aHostCantReplaceTheLocksPart() throws {
    var night = try #require(
      LockNight.ended(
        log: [], sleep: sleepBlock(), since: date(2026, 11, 16, 12), now: date(2026, 11, 17, 9),
        calendar: london
      ).first)
    // Its version comes from the lines of the night, and this one has none.
    #expect(night.version == nil)
    night.version = 4
    let line = try #require(
      NightRecordLine.encode(
        night, calendar: london,
        adding: ["dusk": ["restored": true, "lock_version": 9], "night": "never"]))
    #expect(NightRecordLine.lockVersion(line) == 4)
    let record = try #require(try JSONSerialization.jsonObject(with: line) as? [String: Any])
    #expect(record["night"] as? String == "2026-11-16")
    #expect((record["dusk"] as? [String: Any])?["restored"] as? Bool == true)
  }
}
