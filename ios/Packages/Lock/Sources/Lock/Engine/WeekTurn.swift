import Foundation

/// The week's turn with Dusk closed (#127). The buffers are judged at the first reconcile on or
/// after Monday noon (D83). With only the night's own wakes, a week judged while Dusk stays closed
/// would wait for that night's lock, which DeviceActivity still starts at last week's time. So the
/// monitor also wakes just after noon every day: on Monday that wake judges the week, moves the
/// DeviceActivity schedule to the new lock and hands iOS the heads-ups at their new times. On the
/// other days it changes nothing, unless a missed morning left a shield up (D130). Daily, like
/// every other schedule Dusk sets, rather than weekly: a repeating schedule by hour and minute is
/// the form already checked on device.
public enum WeekTurn {
  /// The daily interval that wakes the monitor: from just after noon, for the platform's minimum.
  public static func window(_ config: LockConfig = .defaults) -> TimeWindow {
    let start = ClockTime(hour: 12).adding(minutes: config.noon.delayMinutes)
    return TimeWindow(start: start, end: start.adding(minutes: TimeWindow.minimumMinutes))
  }

  /// The turn to schedule: once set up, every day, while free nights are left or Dusk is bought.
  /// Monday's judgement needs it while a buffer grows, and personal timing while it holds a start
  /// (Sunday night's end lets that start go; if that wake was missed, the noon wake still does).
  /// Every day it is also the last wake after a night whose end and sweep were all missed, such as
  /// with the phone off across the morning (B-4, D130).
  public static func schedule(_ state: some LockHost, config: LockConfig = .defaults) -> TimeWindow?
  {
    guard state.setupFinishedAt != nil, state.mayLock else { return nil }
    return window(config)
  }
}
