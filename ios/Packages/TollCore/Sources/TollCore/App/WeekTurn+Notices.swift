import Foundation

/// What the wake at the week's turn hands iOS, beside the lock's own part of it (`WeekTurn`).
extension WeekTurn {
  /// The heads-ups to hand iOS after a wake on Monday that changed a buffer, at the lock's new
  /// time; nil when nothing changed today or the switch is off. Whether iOS allows notifications
  /// is the adapter's to check.
  public static func headsUps(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> [HeadsUp]? {
    guard state.headsUp == true else { return nil }
    let week = UnlockSupply.week(containing: now, calendar: calendar, config: config.lock)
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
