import Foundation

/// B-4 with Dusk closed: no shield outlives its night (D14, D130). DeviceActivity wakes the monitor at
/// each window's end and at the sweep after it, but a wake can come late, not at all, or before the
/// first unlock after a restart, when the state file can't be opened.
public enum NightEnd {
  /// One DeviceActivity interval after a window, with three wakes: its start, its warning and its end.
  public struct Sweep: Equatable, Sendable {
    public var start: ClockTime
    public var end: ClockTime
    /// Minutes before the end that the warning comes, as DeviceActivity takes it.
    public var warningMinutes: Int
  }

  /// A minute after the window's end; the warning 15 minutes in, where the sweep used to end; the end
  /// two hours on, for a phone that was off through both.
  public static func sweep(after window: TimeWindow, config: TollConfig = .defaults) -> Sweep {
    let start = window.end.adding(minutes: config.sweep.delayMinutes)
    return Sweep(
      start: start, end: start.adding(minutes: config.sweep.minutes),
      warningMinutes: config.sweep.minutes - config.sweep.warningMinutes)
  }

  /// A schedule's time or warning as whole minutes, however its parts are split; nil with none.
  /// The schedule adapter compares by this, so iOS normalising 105 minutes to 1 hour 45 is no
  /// change.
  public static func minutes(_ parts: DateComponents?) -> Int? {
    guard let parts, parts.day != nil || parts.hour != nil || parts.minute != nil else {
      return nil
    }
    return (parts.day ?? 0) * 1440 + (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
  }

  /// The wakes that come after a window has ended, and the noon wake, which lifts only when no
  /// window holds noon.
  static let afterAnEnd: Set<ReconcileCause> = [.windowEnd, .sweepStart, .sweepEnd, .weekTurn]

  /// A wake after a window's end that couldn't read the state lifts the shield, unless a window Dusk
  /// registered holds now, begun on one of its days (D149). Uncertain after the end means lifted
  /// (B-4). Which store is which block's can't be told without the state (D136), so it lifts all
  /// or none: with the hours unknown (`nil`) it stays, since another block's night may still be
  /// on, and the next wake that can read decides. It stays too while the wake at a lock's end is
  /// still to come (`hold`, D148): that lock began in another time zone, so the hours by this one
  /// can't say it's over.
  public static func liftsUnread(
    _ cause: ReconcileCause, now: Date, hours: WeeklySchedule?, hold: Date?, calendar: Calendar
  ) -> Bool {
    guard afterAnEnd.contains(cause), let hours else { return false }
    if let hold, hold > now { return false }
    return hours.occurrence(containing: now, calendar: calendar) == nil
  }
}
