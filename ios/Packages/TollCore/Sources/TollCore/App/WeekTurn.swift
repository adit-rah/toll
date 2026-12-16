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
  public static func window(_ config: TollConfig = .defaults) -> TimeWindow {
    let start = ClockTime(hour: 12).adding(minutes: config.gap.turnDelayMinutes)
    return TimeWindow(start: start, end: start.adding(minutes: TimeWindow.minimumMinutes))
  }

  /// The turn to schedule: once set up, every day, while free nights are left or Dusk is bought.
  /// Monday's judgement needs it while a buffer grows, and personal timing while it holds a start
  /// (Sunday night's end lets that start go; if that wake was missed, the noon wake still does).
  /// Every day it is also the last wake after a night whose end and sweep were all missed, such as
  /// with the phone off across the morning (B-4, D130).
  public static func schedule(_ state: DuskState, config: TollConfig = .defaults) -> TimeWindow? {
    guard state.setupFinishedAt != nil, state.trial.entitled else { return nil }
    return window(config)
  }

  /// The heads-ups to hand iOS after a wake on Monday that changed a buffer, at the lock's new
  /// time; nil when nothing changed today or the switch is off. Whether iOS allows notifications
  /// is the adapter's to check.
  public static func headsUps(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> [HeadsUp]? {
    guard state.headsUp == true else { return nil }
    let week = UnlockSupply.week(containing: now, calendar: calendar, config: config)
    guard calendar.isDate(now, inSameDayAs: week),
      Gap.Side.allCases.contains(where: { state[$0].change?.week == week })
    else { return nil }
    return HeadsUp.schedule(
      state, screenTime: state.screenTimeAllowed != false, permission: .allowed, now: now,
      calendar: calendar, config: config)
  }

  /// The notice that nights off now use free nights (D146), and Monthly's before its grace runs
  /// out (D163), handed to iOS with them for the same reason.
  public static func notices(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> [LocalNotice] {
    LocalNotice.all(state, permission: .allowed, now: now, calendar: calendar, config: config)
  }

  /// Dawn's reminders, handed to iOS with the heads-ups above: replacing the plan replaces every
  /// pending notification, and bed doesn't move with the buffers, so they go back as they were.
  /// Settings offers the reminder only on a phone whose black is dark, so it's on only there.
  public static func dawnReminders(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> [DawnReminder] {
    DawnReminder.schedule(
      state, oled: true, permission: .allowed, now: now, calendar: calendar, config: config)
  }
}
