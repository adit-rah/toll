import Foundation

/// What the sleep model reads, kept in the ledger (D147) so personal timing's learning comes back
/// after a reinstall once Health's sleep is read back: the planned hours, the night's offset,
/// away all night, and whether the person got home close to bed. All of it is Dusk's own; nothing
/// from Health.
extension NightLedger.Night {
  /// A line of the night log as the ledger keeps it: `init(_:calendar:taps:)`'s facts, and the
  /// model's fields from the record.
  init?(line: Data, calendar: Calendar, config: TollConfig) {
    guard let past = NightRecordLine.past(line, calendar: calendar),
      let record = try? JSONSerialization.jsonObject(with: line) as? [String: Any]
    else { return nil }
    self.init(past, calendar: calendar, taps: config.ledger.tapsPerNight)
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: past.night) ?? past.night
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime]
    func time(_ key: String) -> Date? { (record[key] as? String).flatMap(iso.date(from:)) }
    func minutes(_ date: Date) -> Int {
      let value = Int((date.timeIntervalSince(noon) / 60).rounded())
      return min(max(value, NightLedger.minutes.lowerBound), NightLedger.minutes.upperBound)
    }
    let bed = time("bed") ?? time("planned_bedtime")
    self.bed = bed.map(minutes)
    wake = time("planned_wake").map(minutes)
    offset = (record["action_offset_min"] as? Int).map { min(max($0, -720), 720) }
    away = record["away_all_night"] as? Bool
    home = bed.flatMap { bed in
      time("home_arrival").map { arrival in
        let before = Int((bed.timeIntervalSince(arrival) / 60).rounded())
        return min(max(before, 0), config.ledger.homeBeforeBedCap)
      }
    }
  }
}

extension NightRecordLine {
  /// The contract fields a restored line needs for the sleep model to read it (D147), or none
  /// when the ledger didn't keep the planned hours: a night from a ledger line written before,
  /// which the model then leaves out, as it did. It's no night the model chose a start for, so
  /// its `policy` and `model_version` say "restored", and `action_prob` (1) isn't its chance:
  /// off-policy evaluation leaves these nights out.
  static func modelFields(
    _ night: NightLedger.Night, noon: Date, calendar: Calendar, iso: ISO8601DateFormatter
  ) -> [String: Any] {
    guard let bedMinutes = night.bed, let wakeMinutes = night.wake else { return [:] }
    let bed = noon.addingTimeInterval(TimeInterval(bedMinutes * 60))
    let wake = noon.addingTimeInterval(TimeInterval(wakeMinutes * 60))
    let arrival = night.home.map { bed.addingTimeInterval(TimeInterval(-$0 * 60)) }
    return [
      "planned_bedtime": iso.string(from: bed), "bed": iso.string(from: bed),
      "planned_wake": iso.string(from: wake), "action_offset_min": night.offset ?? 0,
      "action_prob": 1.0, "model_version": restoredPolicy, "policy": restoredPolicy,
      "home_arrival": arrival.map(iso.string(from:)) ?? NSNull(),
      "away_all_night": night.away ?? false,
      // As the night's own record works it out (`NightFacts`): Friday or Saturday's bed.
      "weekend": [6, 7].contains(calendar.component(.weekday, from: bed)),
      "tz_changed": false,
    ]
  }

  /// `policy` and `model_version` on a night brought back from the ledger (D147).
  public static let restoredPolicy = "restored"
}
