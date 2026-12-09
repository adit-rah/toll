import Foundation

extension NightLedger {
  /// Every night in the night log as the ledger keeps it: Dusk's own facts, never Health's sleep.
  public static func nights(
    fromLog lines: [Data], calendar: Calendar, config: TollConfig = .defaults
  ) -> [Night] {
    NightLog.current(lines).compactMap { line in
      NightRecordLine.past(line, calendar: calendar).map {
        Night($0, calendar: calendar, taps: config.ledger.tapsPerNight)
      }
    }
  }

  /// The nights to bring back into the night log: those it doesn't have from before the day of this
  /// phone's setup, or all of them before setup ends. A night from that day on is this phone's own
  /// to record from its log, so a copy from another phone on the same Apple ID never takes its
  /// place.
  public static func restorable(
    _ nights: [Night], log lines: [Data], setup: Date?, calendar: Calendar
  ) -> [Night] {
    let logged = Set(lines.compactMap { NightLog.fields($0)?.night })
    let before = setup.map { NightRecordLine.key($0, calendar: calendar) }
    return nights.filter { night in
      !logged.contains(night.key) && before.map { night.key < $0 } ?? true
    }
  }
}

extension NightLedger.Night {
  init(_ past: PastNight, calendar: Calendar, taps limit: Int) {
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: past.night) ?? past.night
    func minutes(_ date: Date) -> Int {
      let value = Int((date.timeIntervalSince(noon) / 60).rounded())
      return min(max(value, NightLedger.minutes.lowerBound), NightLedger.minutes.upperBound)
    }
    func count(_ value: Int?) -> Int? { value.map { min(max($0, 0), 999) } }
    self.init(
      key: NightRecordLine.key(past.night, calendar: calendar), ran: past.ran,
      start: past.start.map(minutes), end: past.end.map(minutes),
      locked: past.locked.map { min(Int(($0 / 60).rounded()), NightLedger.minutes.upperBound) },
      pauses: count(past.pauses), reaches: count(past.reaches),
      lastReach: past.lastReach.map(minutes),
      taps: past.taps.map { $0.sorted().suffix(limit).map(minutes) })
  }
}

extension NightRecordLine {
  /// A night brought back from the ledger (D143), as a line of the night log: what Your sleep, the
  /// sky and the trends read, and `dusk.restored`. It has none of the sleep model's planned hours,
  /// so neither model reader takes it (`ModelCache.current`, `latest` in Python), and Health's
  /// sleep reaches it as any night's does, by a correction.
  public static func restored(_ night: NightLedger.Night, calendar: Calendar) -> Data? {
    let day = DateFormatter()
    day.calendar = calendar
    day.timeZone = calendar.timeZone
    day.locale = Locale(identifier: "en_US_POSIX")
    day.dateFormat = "yyyy-MM-dd"
    guard let date = day.date(from: night.key),
      let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)
    else { return nil }
    let iso = ISO8601DateFormatter()
    iso.timeZone = calendar.timeZone
    iso.formatOptions = [.withInternetDateTime]
    func time(_ minutes: Int?) -> Any {
      minutes.map { iso.string(from: noon.addingTimeInterval(TimeInterval($0 * 60))) } ?? NSNull()
    }
    func number(_ value: Int?) -> Any { value ?? NSNull() }
    var dusk: [String: Any] = [
      "by": Writer.app.rawValue, "restored": true, "ran": night.ran,
      "last_reach": time(night.lastReach),
    ]
    if let locked = night.locked { dusk["locked_min"] = locked }
    if let taps = night.taps {
      dusk["taps"] = taps.map { iso.string(from: noon.addingTimeInterval(TimeInterval($0 * 60))) }
    }
    let record: [String: Any] = [
      "record": format, "rev": 1, "night": night.key,
      "block_start": time(night.start), "block_end": time(night.end),
      "block_screens": number(night.reaches), "unlocks_used": number(night.pauses),
      "sleep_onset": NSNull(), "wake": NSNull(), "asleep_min": NSNull(), "awake_min": NSNull(),
      "sleep_source": NSNull(), "dusk": dusk,
    ]
    return try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
  }

  static func isRestored(_ record: [String: Any]) -> Bool {
    (record["dusk"] as? [String: Any])?["restored"] as? Bool ?? false
  }
}

extension NightLog {
  /// Appends the ledger's nights the log doesn't have yet; how many, or nil if one couldn't be
  /// written.
  @discardableResult
  public func restore(_ nights: [NightLedger.Night], calendar: Calendar) -> Int? {
    // On a fresh install this makes the file, which Health's sleep then joins (D131).
    defer { AppGroup.keepOutOfBackup(url) }
    let known = Set(lines().compactMap { Self.fields($0)?.night })
    var added = 0
    for night in nights.sorted(by: { $0.key < $1.key }) where !known.contains(night.key) {
      guard let line = NightRecordLine.restored(night, calendar: calendar),
        CoordinatedFile.append(line + Data([0x0A]), to: url)
      else { return nil }
      added += 1
    }
    return added
  }

  /// The nights brought back from the ledger: how many, and the earliest still without Health's
  /// sleep, for reading it back (`NightLedger.Restored.readBack`).
  public func restored(calendar: Calendar) -> NightLedger.Restored {
    var restored = NightLedger.Restored(count: 0, earliestWithoutSleep: nil)
    for line in current() {
      guard let record = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
        NightRecordLine.isRestored(record)
      else { continue }
      restored.count += 1
      if record["sleep_onset"] is String { continue }
      if restored.earliestWithoutSleep == nil,
        let past = NightRecordLine.past(line, calendar: calendar)
      {
        restored.earliestWithoutSleep = past.night
      }
    }
    return restored
  }
}

extension NightLedger {
  public struct Restored: Equatable, Sendable {
    public var count: Int
    public var earliestWithoutSleep: Date?

    public init(count: Int, earliestWithoutSleep: Date?) {
      self.count = count
      self.earliestWithoutSleep = earliestWithoutSleep
    }

    /// From when Health's sleep is read for the nightly corrections: back to the earliest night
    /// brought back without it while more nights have come back than were read back for (`done`),
    /// so it's read once after each restore, not at every opening; otherwise `recent`.
    public func readBack(recent: Date, done: Int) -> Date {
      guard count > done, let earliest = earliestWithoutSleep else { return recent }
      return min(recent, earliest)
    }
  }
}
