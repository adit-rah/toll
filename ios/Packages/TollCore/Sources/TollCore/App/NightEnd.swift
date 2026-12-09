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

  /// The wakes that come after a window has ended, and the noon wake, which lifts only when no
  /// window holds noon.
  static let afterAnEnd: Set<ReconcileCause> = [.windowEnd, .sweepStart, .sweepEnd, .weekTurn]

  /// A wake after a window's end that couldn't read the state lifts the shield, unless a window Dusk
  /// registered holds now (the names carry their times). Uncertain after the end means lifted
  /// (B-4); a block that should still be on comes back at the next wake that can read. With no
  /// windows read at all, nothing holds now, so it lifts too.
  public static func liftsUnread(
    _ cause: ReconcileCause, now: Date, windows: [TimeWindow], calendar: Calendar
  ) -> Bool {
    afterAnEnd.contains(cause) && !windows.contains { $0.contains(now, calendar: calendar) }
  }
}
