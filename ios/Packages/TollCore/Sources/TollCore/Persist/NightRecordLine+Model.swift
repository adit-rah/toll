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

// The sleep model's contract 1 fields, beside the lock's in the night's record, with the names and
// formats `datascience/` and `SleepModel.NightRecord` read. Both ignore `dusk`. Health's fields stay
// empty until the app reads sleep (#86).
extension NightRecordLine {
  /// `policy` on a night personal timing held a start for (D66, D99), as both model readers read it.
  public static let held = "held"

  public static func encode(
    _ facts: NightFacts, calendar: Calendar, model: ModelStamp, rev: Int = 1, by: Writer = .app
  ) -> Data? {
    encode(facts.lock, calendar: calendar, rev: rev, by: by, adding: fields(facts, model: model))
  }

  static func fields(_ facts: NightFacts, model: ModelStamp) -> [String: Any] {
    var fields: [String: Any] = [
      // The lock is bed minus `gap_min` plus `action_offset_min` to wake plus `after_min` (#144,
      // D99).
      "gap_min": facts.gap,
      "after_min": facts.after,
      "action_offset_min": facts.hold?.offset ?? 0,
      "action_prob": facts.hold?.prob ?? 1.0,
      "model_version": model.version,
      "policy": facts.hold == nil ? model.policy : held,
      "sleep_onset": NSNull(),
      "wake": NSNull(),
      "asleep_min": NSNull(),
      "awake_min": NSNull(),
      "sleep_source": NSNull(),
      // Private (D80): which helper before bed was last opened, or null. Never shown, never counted.
      "helper": facts.helper.map { $0.rawValue as Any } ?? NSNull(),
    ]
    // Personal timing's week (D99), on every night of it, the lock's or not: the model reads the
    // hold back from the latest line after a rebuild (`SleepModel.Hold.latest`).
    if let hold = facts.hold {
      fields["hold_start"] = hold.start
      fields["settled"] = hold.settled
    }
    return fields
  }
}

extension NightLog {
  @discardableResult
  public func record(
    _ nights: [NightFacts], calendar: Calendar, model: ModelStamp,
    by writer: NightRecordLine.Writer = .app, known lines: [Data]? = nil
  ) -> Int? {
    let byNight = Dictionary(
      nights.map { ($0.lock.night, $0) }, uniquingKeysWith: { first, _ in first })
    return record(nights.map(\.lock), calendar: calendar, by: writer, known: lines) {
      byNight[$0.night].map { NightRecordLine.fields($0, model: model) } ?? [:]
    }
  }
}

extension NightKeeper {
  /// `keep`, with the model's fields in each record.
  @discardableResult
  public func keep(
    _ state: DuskState, model: ModelStamp, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> Int? {
    keep(state, now: now, calendar: calendar, config: config.lock) {
      state.fields(for: $0, model: model)
    }
  }

  /// `keepRecent`, with the model's fields in each record.
  @discardableResult
  public func keepRecent(
    _ state: DuskState, model: ModelStamp, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> Int? {
    keepRecent(state, now: now, calendar: calendar, config: config.lock) {
      state.fields(for: $0, model: model)
    }
  }
}

extension DuskState {
  fileprivate func fields(for night: LockNight, model: ModelStamp) -> [String: Any] {
    NightRecordLine.fields(
      NightFacts(lock: night, gap: gap, after: after, timing: timing), model: model)
  }
}
