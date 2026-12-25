import Foundation

/// A person whose state file lost their night is brought back from what survives (#140): the
/// latest night record holds the night's hours and its gap, and the app puts the free nights'
/// start back from the Keychain at its next launch (`TrialClock.settle`). The night's apps can't
/// come back from a record, so Tonight says so until they're chosen again (`nightNeedsApps`).
/// Setup shows again only when there's no record to start from.
enum Recovery {
  static func restoreNight(_ state: inout DuskState, from record: [String: Any]?, now: Date) {
    guard state.sleepBlock == nil else { return }
    guard let record, let window = window(record) else {
      state.setupFinishedAt = nil
      return
    }
    let gap = (record["gap_min"] as? Int).map { min(max($0, 0), TollConfig.defaults.gap.manualMax) }
    let after = (record["after_min"] as? Int).map {
      min(max($0, 0), TollConfig.defaults.after.manualMax)
    }
    state.blocks.insert(
      // A fixed id, so every process that reads the lost file before one saves brings back the
      // same night, and the log's lines for it still name it.
      Block(
        id: state.block(Migration.sleepID) == nil ? Migration.sleepID : .make(),
        name: Copy.Setup.nightName, kind: .sleep, place: nil,
        schedule: .everyDay(window), apps: nil),
      at: 0)
    state.recoveredAt = now
    if state.setupFinishedAt == nil {
      state.gap = Gap()
      state.gap.minutes = gap ?? 0
      state.after = .none(target: TollConfig.defaults.after.target)
      state.after.minutes = after ?? 0
      state.setupFinishedAt = now
      restoreTiming(&state, from: record)
    }
  }

  /// Personal timing comes back with the week's start from a night it held one (D99): it needed
  /// Health (D65), so that comes back on too. The engine lets the start go at its week's end.
  static func restoreTiming(_ state: inout DuskState, from record: [String: Any]) {
    guard record["policy"] as? String == NightRecordLine.held,
      let start = record["hold_start"] as? String, Timing.week(start) != nil,
      let offset = record["action_offset_min"] as? Int,
      let prob = record["action_prob"] as? Double
    else { return }
    let hold = Timing.Hold(
      start: start, offset: offset, prob: prob, settled: record["settled"] as? Bool ?? false)
    state.timing.on = true
    state.health = true
    state.timing.history = [Timing.Entry(night: Date(timeIntervalSince1970: 0), hold: hold)]
  }

  /// Bed to wake, as the clock read them that night: the record's times are written in the phone's
  /// own zone, so the hours and minutes in the text are the night's.
  static func window(_ record: [String: Any]) -> TimeWindow? {
    func clock(_ key: String) -> ClockTime? {
      guard let text = record[key] as? String, let t = text.firstIndex(of: "T") else { return nil }
      let parts = text[text.index(after: t)...].prefix(5).split(separator: ":").compactMap {
        Int($0)
      }
      guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else {
        return nil
      }
      return ClockTime(hour: parts[0], minute: parts[1])
    }
    guard let bed = clock("bed") ?? clock("planned_bedtime"), let wake = clock("planned_wake")
    else { return nil }
    let window = TimeWindow(start: bed, end: wake)
    return window.isValid ? window : nil
  }
}

extension NightLog {
  /// The newest night's record, for bringing a lost night back (`Recovery`). A night brought back
  /// from the ledger has no hours to bring back, so the newest this phone recorded is taken (D143).
  func latestRecord() -> [String: Any]? {
    current().reversed().lazy
      .compactMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
      .first { !NightRecordLine.isRestored($0) }
  }
}
