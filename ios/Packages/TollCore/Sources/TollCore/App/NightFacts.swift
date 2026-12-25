import Foundation

/// One Sleep night as Dusk saw it (#51): the lock's part of it (`LockNight`), read as if it were
/// here, with the buffers and personal timing's start it ran with and the helper opened before bed.
/// The night record carries these, beside Health's sleep (#86), for the improvement measures (#87)
/// and the sleep model (#59).
@dynamicMemberLookup
public struct NightFacts: Equatable, Sendable {
  public var lock: LockNight
  /// Minutes the lock started before bed that night, before personal timing moved it.
  public var gap: Int
  /// Minutes the lock stayed on after wake that night (#144).
  public var after: Int
  /// Personal timing's start for the night's week (D99), when one was in force; the lock started
  /// its offset from the plan, bed minus `gap`.
  public var hold: Timing.Hold?

  init(lock: LockNight, gap: Int, after: Int = 0, hold: Timing.Hold? = nil) {
    self.lock = lock
    self.gap = gap
    self.after = after
    self.hold = hold
  }

  init(lock: LockNight, gap: Gap, after: Gap, timing: Timing) {
    self.init(
      lock: lock, gap: gap.minutes(forNight: lock.night),
      after: after.minutes(forNight: lock.night), hold: timing.hold(forNight: lock.night))
  }

  public subscript<T>(dynamicMember path: WritableKeyPath<LockNight, T>) -> T {
    get { lock[keyPath: path] }
    set { lock[keyPath: path] = newValue }
  }

  public subscript<T>(dynamicMember path: KeyPath<LockNight, T>) -> T { lock[keyPath: path] }

  /// The last helper opened before bed that night (D80): private, for the pilot, never shown.
  public var helper: Helper? { lock.lastHelper?.helper }

  /// `LockNight.ended`, each night's lock starting the gap it had then before bed (D76), moved by
  /// the week's start personal timing held then (D99), and ending the buffer it had then after wake
  /// (#144).
  public static func ended(
    log: [Transition], sleep: Block, gap: Gap = Gap(), after: Gap = Gap(),
    timing: Timing = Timing(), since setup: Date?, now: Date, calendar: Calendar,
    regret: TimeInterval = 120, sweep: TimeInterval = TollConfig.defaults.sweep.reach,
    off: [DuskOff] = [], location: LocationMode = .places,
    record: TollConfig.Record = TollConfig.defaults.record
  ) -> [NightFacts] {
    LockNight.ended(
      log: log, sleep: sleep, margins: NightMargins.by(gap, after, timing), since: setup, now: now,
      calendar: calendar, regret: regret, sweep: sweep, off: off, location: location,
      record: record
    ).map { NightFacts(lock: $0, gap: gap, after: after, timing: timing) }
  }
}

extension NightMargins {
  /// Each night's margins by the buffers and personal timing's start it had, by the day it starts.
  static func by(_ gap: Gap, _ after: Gap, _ timing: Timing) -> (Date) -> NightMargins {
    { night in
      NightMargins(
        before: max(
          0, gap.minutes(forNight: night) - (timing.hold(forNight: night)?.offset ?? 0)),
        after: after.minutes(forNight: night))
    }
  }
}
