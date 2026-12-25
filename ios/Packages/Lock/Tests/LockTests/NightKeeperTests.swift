import Foundation
import Testing

@testable import Lock

/// #140 risks 3 and 4: every night is recorded before the transition log is trimmed, the monitor
/// records it at its sweep, and every line says its own format and revision, with the model version
/// taken from the artifact.
struct NightKeeperTests {
  struct Files {
    let folder: URL
    var keeper: NightKeeper {
      NightKeeper(
        transitions: TransitionLog(url: folder.appending(path: "transitions.jsonl")),
        nights: NightLog(url: folder.appending(path: "nights.jsonl")))
    }

    init() {
      folder = FileManager.default.temporaryDirectory.appending(
        path: "nights-\(UUID().uuidString)", directoryHint: .isDirectory)
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func log(_ lines: [Transition]) {
      for line in lines { keeper.transitions.append(line) }
    }
  }

  func line(_ at: Date, _ cause: ReconcileCause, on: Bool) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: on, changed: true, home: true, inWindow: on, entitled: true,
      active: on ? [BlockID("sleep")] : [])
  }

  /// Monday night, 10:30 pm to 7 am, with one "Never mind".
  var monday: [Transition] {
    [
      line(date(2026, 11, 16, 10), .foreground, on: false),
      line(date(2026, 11, 16, 22, 30), .windowStart, on: true),
      line(date(2026, 11, 16, 23, 10), .blockScreen, on: true),
      line(date(2026, 11, 17, 7), .windowEnd, on: false),
    ]
  }

  var state: SavedLock {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 9)
    return state
  }

  /// Tuesday's wakes, enough of them to push Monday out of the log's 2000 lines.
  func busyTuesday(_ count: Int) -> [Transition] {
    (0..<count).map {
      line(date(2026, 11, 17, 9).addingTimeInterval(Double($0)), .foreground, on: false)
    }
  }

  @Test func theMonitorRecordsTheNightAtItsSweepAndTheAppDoesntAgain() throws {
    let files = Files()
    files.log(monday)
    let sweep = date(2026, 11, 17, 7, 1)
    #expect(files.keeper.keepRecent(state, now: sweep, calendar: london) == 1)
    #expect(files.keeper.keepRecent(state, now: sweep, calendar: london) == 0)
    #expect(
      files.keeper.keep(state, now: date(2026, 11, 17, 9), calendar: london) == 0)
    let lines = files.keeper.nights.lines()
    #expect(lines.count == 1)
    let record = try #require(try JSONSerialization.jsonObject(with: lines[0]) as? [String: Any])
    #expect((record["dusk"] as? [String: Any])?["by"] as? String == "monitor")
  }

  /// A busy evening fills the end of the log: the monitor reads only that end, and leaves a night
  /// it can't see from noon to the app, which reads the whole log.
  @Test func theMonitorLeavesANightItCantSeeWhole() throws {
    let files = Files()
    let evening = (0..<700).map {
      line(date(2026, 11, 16, 13).addingTimeInterval(Double($0 * 10)), .foreground, on: false)
    }
    files.log(Array(monday.prefix(1)) + evening + monday.dropFirst())
    let sweep = date(2026, 11, 17, 7, 1)
    #expect(files.keeper.keepRecent(state, now: sweep, calendar: london) == 0)
    #expect(files.keeper.keep(state, now: sweep, calendar: london) == 1)
  }

  /// A night that can't be written keeps the log untrimmed, so the next opening tries again.
  @Test func aNightThatCantBeWrittenKeepsTheLog() throws {
    let files = Files()
    let blocked = files.folder.appending(path: "nights.jsonl")
    try FileManager.default.createDirectory(at: blocked, withIntermediateDirectories: true)
    files.log(monday + busyTuesday(TransitionLog.maxLines + 50))
    #expect(
      files.keeper.keep(state, now: date(2026, 11, 17, 18), calendar: london) == nil)
    #expect(files.keeper.transitions.read(limit: .max).count == TransitionLog.maxLines + 54)
  }
}
