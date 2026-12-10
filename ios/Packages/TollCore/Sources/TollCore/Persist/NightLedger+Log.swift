import Foundation

extension NightLedger {
  /// Every night in the night log as the ledger keeps it: Dusk's own facts, never Health's sleep.
  public static func nights(
    fromLog lines: [Data], calendar: Calendar, config: TollConfig = .defaults
  ) -> [Night] {
    NightLog.current(lines).compactMap { Night(line: $0, calendar: calendar, config: config) }
  }

  /// The nights to bring back into the night log: those it doesn't have from before the first night
  /// this phone recorded itself, or, with none yet, from before tonight. A night from then on is
  /// this phone's own to record, so another phone's copy of it never takes its place. Not the day
  /// of setup: a phone restored from a backup keeps its setup but starts the night log again
  /// (D131), and its nights must come back too.
  public static func restorable(
    _ nights: [Night], log lines: [Data], now: Date, calendar: Calendar
  ) -> [Night] {
    let past = NightLog.current(lines).compactMap { NightRecordLine.past($0, calendar: calendar) }
    let logged = Set(past.map { key($0.night, calendar: calendar) })
    let own = past.filter { !$0.restored }.map { key($0.night, calendar: calendar) }.min()
    let before = own ?? key(nightKey(now, calendar), calendar: calendar)
    return nights.filter { !logged.contains($0.key) && $0.key < before }
  }

  /// Whether this phone may create the iCloud copy of a year's item that it found missing: only
  /// once its own first night is `ledger.shareAfterDays` old, so a new phone gives iCloud Keychain
  /// time to bring the old phone's item before writing one of its own, which could replace it.
  /// The copy on this phone is made at once.
  public static func mayShare(
    log lines: [Data], now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> Bool {
    let own = NightLog.current(lines).compactMap { NightRecordLine.past($0, calendar: calendar) }
      .filter { !$0.restored }.map(\.night).min()
    guard let own,
      let ready = calendar.date(byAdding: .day, value: config.ledger.shareAfterDays, to: own)
    else { return false }
    return now >= ready
  }

  /// A night's key in the ledger: its day as `yyyy-MM-dd` in the Gregorian calendar, whatever the
  /// phone's calendar, so a Japanese or Buddhist year never names an item. The night log's own key
  /// follows the phone's calendar (`NightRecordLine.key`); the two meet through the night's date.
  public static func key(_ night: Date, calendar: Calendar) -> String {
    gregorian(calendar.timeZone).string(from: night)
  }

  /// The night a ledger key names, at the start of its day in the phone's time zone.
  static func day(_ key: String, calendar: Calendar) -> Date? {
    gregorian(calendar.timeZone).date(from: key).map { calendar.startOfDay(for: $0) }
  }

  /// The year a moment falls in, as the ledger's items are named.
  public static func year(_ date: Date, calendar: Calendar) -> Int {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    return gregorian.component(.year, from: date)
  }

  private static func gregorian(_ zone: TimeZone) -> DateFormatter {
    let day = DateFormatter()
    day.calendar = Calendar(identifier: .gregorian)
    day.timeZone = zone
    day.locale = Locale(identifier: "en_US_POSIX")
    day.dateFormat = "yyyy-MM-dd"
    return day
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
      key: NightLedger.key(past.night, calendar: calendar), ran: past.ran,
      start: past.start.map(minutes), end: past.end.map(minutes),
      locked: past.locked.map { min(Int(($0 / 60).rounded()), NightLedger.minutes.upperBound) },
      pauses: count(past.pauses), reaches: count(past.reaches),
      lastReach: past.lastReach.map(minutes),
      taps: past.taps.map { $0.sorted().suffix(limit).map(minutes) }, off: past.off)
  }
}

extension NightRecordLine {
  /// A night brought back from the ledger (D143), as a line of the night log: what Your sleep, the
  /// sky and the trends read, and `dusk.restored`. With the model's fields kept (D147) it's a
  /// contract record the model learns from once Health's sleep reaches it, by a correction as any
  /// night's does (`modelFields`); without them neither model reader takes it.
  public static func restored(_ night: NightLedger.Night, calendar: Calendar) -> Data? {
    guard let date = NightLedger.day(night.key, calendar: calendar),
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
      // Off comes back as Off (D141, D74's name), not as a night that didn't lock.
      "paused": night.off && !night.ran,
      "last_reach": time(night.lastReach),
    ]
    if let locked = night.locked { dusk["locked_min"] = locked }
    if let taps = night.taps {
      dusk["taps"] = taps.map { iso.string(from: noon.addingTimeInterval(TimeInterval($0 * 60))) }
    }
    var record: [String: Any] = [
      "record": format, "rev": 1, "night": key(date, calendar: calendar),
      "block_start": time(night.start), "block_end": time(night.end),
      "block_screens": number(night.reaches), "unlocks_used": number(night.pauses),
      "sleep_onset": NSNull(), "wake": NSNull(), "asleep_min": NSNull(), "awake_min": NSNull(),
      "sleep_source": NSNull(), "dusk": dusk,
    ]
    record.merge(modelFields(night, noon: noon, calendar: calendar, iso: iso)) { _, model in model }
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
    let known = Set(
      lines().compactMap { NightRecordLine.past($0, calendar: calendar) }
        .map { NightLedger.key($0.night, calendar: calendar) })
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
