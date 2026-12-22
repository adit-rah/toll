import Foundation

/// The model and policy that chose a night's start, as the record says: from the artifact the app
/// runs, never a constant beside it (#140).
public struct ModelStamp: Sendable, Equatable {
  public var version: String
  public var policy: String

  public init(version: String, policy: String) {
    self.version = version
    self.policy = policy
  }

  /// The block runs on its plan (D62). A night personal timing held a start for says "held"
  /// instead, whatever the stamp (D99).
  public static func fixed(_ version: String) -> ModelStamp {
    ModelStamp(version: version, policy: "fixed")
  }
}

/// The night record as a line of the night log (#51): the sleep model's contract 1 fields, with the
/// names and formats `datascience/` and `SleepModel.NightRecord` read, plus Dusk's own signals under
/// `dusk`, which both ignore. Health's fields stay empty until the app reads sleep (#86).
public enum NightRecordLine {
  /// The line's own format. 1 had no `record` or `rev`; 2 added both (#140); 3 the buffer after
  /// waking, `after_min`, and Health's sleep in a correction (#144). A line without them is format
  /// 1, revision 1.
  public static let format = 3
  /// `policy` on a night personal timing held a start for (D66, D99), as both model readers read it.
  public static let held = "held"

  /// Who wrote a line, under `dusk.by`: the monitor at the night's sweep, or the app on opening.
  public enum Writer: String, Sendable {
    case app, monitor
  }

  public static func encode(
    _ facts: NightFacts, calendar: Calendar, model: ModelStamp, rev: Int = 1, by: Writer = .app
  ) -> Data? {
    let iso = ISO8601DateFormatter()
    iso.timeZone = calendar.timeZone
    iso.formatOptions = [.withInternetDateTime]
    func time(_ date: Date?) -> Any { date.map(iso.string(from:)) ?? NSNull() }
    var record: [String: Any] = [
      "record": format,
      "rev": rev,
      "night": key(facts.night, calendar: calendar),
      // Planned sleep, bed to wake, never the lock: sleep is measured from bed (D76). The lock is
      // bed minus `gap_min` plus `action_offset_min` to wake plus `after_min` (#144, D99).
      "planned_bedtime": time(facts.bed),
      "bed": time(facts.bed),
      "gap_min": facts.gap,
      "after_min": facts.after,
      "planned_wake": time(facts.wake),
      "block_start": time(facts.blockStart),
      "block_end": time(facts.blockStart == nil ? nil : facts.blockEnd ?? facts.plannedEnd),
      "action_offset_min": facts.hold?.offset ?? 0,
      "action_prob": facts.hold?.prob ?? 1.0,
      "model_version": model.version,
      "policy": facts.hold == nil ? model.policy : held,
      "home_arrival": time(facts.homeArrival),
      "away_all_night": facts.away,
      "weekend": facts.weekend,
      "tz_changed": false,
      "block_screens": facts.stops + facts.doorAsks,
      "unlocks_used": facts.unlocksUsed,
      "unlocks_returned": facts.unlocksReturned,
      "sleep_onset": NSNull(),
      "wake": NSNull(),
      "asleep_min": NSNull(),
      "awake_min": NSNull(),
      "sleep_source": NSNull(),
      // Private (D80): which helper before bed was last opened, or null. Never shown, never counted.
      "helper": facts.helper.map { $0.rawValue as Any } ?? NSNull(),
      "dusk": [
        "by": by.rawValue,
        "ran": facts.ran,
        "outcome": facts.outcome.rawValue,
        "stops": facts.stops,
        "door_asks": facts.doorAsks,
        "last_reach": time(facts.lastReach),
        "paused": facts.paused,
        "screen_time_off": facts.screenTimeOff,
        "locked_min": Int((facts.locked / 60).rounded()),
        "taps": facts.taps.map(iso.string(from:)),
        "pauses_before": facts.pausesBefore,
        "pauses_after": facts.pausesAfter,
        "waits": facts.waits,
        "waits_cancelled": facts.waitsCancelled,
      ] as [String: Any],
    ]
    // Personal timing's week (D99), on every night of it, the lock's or not: the model reads the
    // hold back from the latest line after a rebuild (`SleepModel.Hold.latest`).
    if let hold = facts.hold {
      record["hold_start"] = hold.start
      record["settled"] = hold.settled
    }
    return try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
  }

  /// The night's key as the line writes it: the day it starts, noon to noon.
  static func key(_ night: Date, calendar: Calendar) -> String {
    let day = DateFormatter()
    day.calendar = calendar
    day.timeZone = calendar.timeZone
    day.locale = Locale(identifier: "en_US_POSIX")
    day.dateFormat = "yyyy-MM-dd"
    return day.string(from: night)
  }
}

/// The night log in the App Group: one record per ended Sleep night, appended and never rewritten,
/// so the nights outlive the transition log's 2000 lines. A correction is a new line for the same
/// night with a higher `rev`; every reader takes the highest (#140). It holds Health's sleep, so
/// `record` and `correct` keep it out of backups, a file from an earlier build too (D131).
public struct NightLog: Sendable {
  public let url: URL

  public init(url: URL = AppGroup.file("nights.jsonl")) {
    self.url = url
  }

  /// Appends the nights not yet in the file; returns how many, or nil if any couldn't be written.
  /// `known` limits the check to the lines already read, for the monitor, which reads only the
  /// file's end.
  @discardableResult
  public func record(
    _ nights: [NightFacts], calendar: Calendar, model: ModelStamp,
    by writer: NightRecordLine.Writer = .app, known lines: [Data]? = nil
  ) -> Int? {
    defer { AppGroup.keepOutOfBackup(url) }
    let known = Set((lines ?? self.lines()).compactMap { Self.fields($0)?.night })
    var added = 0
    for facts in nights where !known.contains(NightRecordLine.key(facts.night, calendar: calendar))
    {
      guard let line = NightRecordLine.encode(facts, calendar: calendar, model: model, by: writer)
      else { return nil }
      guard CoordinatedFile.append(line + Data([0x0A]), to: url) else { return nil }
      added += 1
    }
    return added
  }

  /// The raw lines, oldest first, for export and for the measures (#87).
  public func lines() -> [Data] {
    (CoordinatedFile.read(url) ?? Data()).split(separator: 0x0A).map { Data($0) }
  }

  /// One line per night, its highest revision (the first written of equals), in night order.
  public func current() -> [Data] {
    Self.current(lines())
  }

  static func current(_ lines: [Data]) -> [Data] {
    var best: [String: (rev: Int, line: Data)] = [:]
    for line in lines {
      guard let fields = fields(line) else { continue }
      if let held = best[fields.night], held.rev >= fields.rev { continue }
      best[fields.night] = (fields.rev, line)
    }
    return best.sorted { $0.key < $1.key }.map(\.value.line)
  }

  /// The newest night's record, for bringing a lost night back (`Recovery`). A night brought back
  /// from the ledger has no hours to bring back, so the newest this phone recorded is taken (D143).
  func latestRecord() -> [String: Any]? {
    current().reversed().lazy
      .compactMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
      .first { !NightRecordLine.isRestored($0) }
  }

  static func fields(_ line: Data) -> (night: String, rev: Int)? {
    guard let record = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
      let night = record["night"] as? String
    else { return nil }
    return (night, record["rev"] as? Int ?? 1)
  }
}
