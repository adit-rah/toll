import Foundation

/// The night record as a line of the night log (#51): the night as planned and as locked, in the
/// names and formats its readers have always had, with the lock's own signals under `dusk`. Whoever
/// has more to say of the night adds its fields to the line.
public enum NightRecordLine {
  /// The line's own format. 1 had no `record` or `rev`; 2 added both (#140); 3 the buffer after
  /// waking, `after_min`, and Health's sleep in a correction (#144). A line without them is format
  /// 1, revision 1.
  public static let format = 3
  /// Who wrote a line, under `dusk.by`: the monitor at the night's sweep, or the app on opening.
  public enum Writer: String, Sendable {
    case app, monitor
  }

  /// `adding`: what the line says beside the lock's part, which it can't replace.
  public static func encode(
    _ facts: LockNight, calendar: Calendar, rev: Int = 1, by: Writer = .app,
    adding: [String: Any] = [:]
  ) -> Data? {
    let iso = ISO8601DateFormatter()
    iso.timeZone = calendar.timeZone
    iso.formatOptions = [.withInternetDateTime]
    func time(_ date: Date?) -> Any { date.map(iso.string(from:)) ?? NSNull() }
    var record: [String: Any] = [
      "record": format,
      "rev": rev,
      "night": key(facts.night, calendar: calendar),
      // Planned sleep, bed to wake, never the lock: sleep is measured from bed (D76).
      "planned_bedtime": time(facts.bed),
      "bed": time(facts.bed),
      "planned_wake": time(facts.wake),
      "block_start": time(facts.blockStart),
      "block_end": time(facts.blockStart == nil ? nil : facts.blockEnd ?? facts.plannedEnd),
      "home_arrival": time(facts.homeArrival),
      "away_all_night": facts.away,
      "weekend": facts.weekend,
      "tz_changed": false,
      "block_screens": facts.stops + facts.doorAsks,
      "unlocks_used": facts.unlocksUsed,
      "unlocks_returned": facts.unlocksReturned,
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
        lockVersionKey: facts.version.map { $0 as Any } ?? NSNull(),
      ] as [String: Any],
    ]
    record.merge(adding) { mine, added in
      guard let mine = mine as? [String: Any], let added = added as? [String: Any] else {
        return mine
      }
      return mine.merging(added) { mine, _ in mine }
    }
    return try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
  }

  private static let lockVersionKey = "lock_version"

  /// The version of the lock that locked this night (`LockVersion`); nil when it isn't known.
  public static func lockVersion(_ line: Data) -> Int? {
    let record = try? JSONSerialization.jsonObject(with: line) as? [String: Any]
    return (record?["dusk"] as? [String: Any])?[lockVersionKey] as? Int
  }

  /// The night's key as the line writes it: the day it starts, noon to noon.
  public static func key(_ night: Date, calendar: Calendar) -> String {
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
    _ nights: [LockNight], calendar: Calendar, by writer: NightRecordLine.Writer = .app,
    known lines: [Data]? = nil, adding: (LockNight) -> [String: Any] = { _ in [:] }
  ) -> Int? {
    defer { AppGroup.keepOutOfBackup(url) }
    let known = Set((lines ?? self.lines()).compactMap { Self.fields($0)?.night })
    var added = 0
    for facts in nights where !known.contains(NightRecordLine.key(facts.night, calendar: calendar))
    {
      guard
        let line = NightRecordLine.encode(
          facts, calendar: calendar, by: writer, adding: adding(facts))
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

  public static func current(_ lines: [Data]) -> [Data] {
    var best: [String: (rev: Int, line: Data)] = [:]
    for line in lines {
      guard let fields = fields(line) else { continue }
      if let held = best[fields.night], held.rev >= fields.rev { continue }
      best[fields.night] = (fields.rev, line)
    }
    return best.sorted { $0.key < $1.key }.map(\.value.line)
  }

  public static func fields(_ line: Data) -> (night: String, rev: Int)? {
    guard let record = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
      let night = record["night"] as? String
    else { return nil }
    return (night, record["rev"] as? Int ?? 1)
  }
}
