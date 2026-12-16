import Foundation

/// The day before Monthly's grace after its renewal date runs out (D163): one notification that
/// opening Dusk checks the subscription. A subscriber who never opens Dusk, and has no home that
/// relaunches it, would otherwise find a night unlocked with no word why. Only for one that
/// renews, while Apple granted access, with notifications allowed; each time the app reads a
/// renewal the date moves on, and the notice with it.
public enum SubscriptionNotice {
  public static let kind = "monthly-"

  public static func notices(
    _ state: DuskState, permission: NotificationPermission, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> [LocalNotice] {
    guard permission == .allowed, !state.trial.purchased, let monthly = state.trial.subscription,
      monthly.status.grantsAccess, monthly.renews
    else { return [] }
    let lapse = monthly.lapse(config)
    guard let at = time(before: lapse, state: state, calendar: calendar, config: config), at > now
    else { return [] }
    return [
      LocalNotice(
        at: at, title: Copy.Plans.noticeTitle,
        body: Copy.Plans.noticeBody(
          day: Copy.Plans.day(lapse, calendar: calendar), time: Copy.time(lapse, in: calendar)),
        kind: kind)
    ]
  }

  /// `subscription.noticeHour` the day before the lapse, by day like the skips' notice (D146).
  /// Inside the night's hours (sleep in the day) it moves to that night's end, or, if that isn't
  /// before the lapse, an hour before the night starts.
  static func time(before lapse: Date, state: DuskState, calendar: Calendar, config: TollConfig)
    -> Date?
  {
    guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: lapse),
      let at = calendar.date(
        bySettingHour: config.subscription.noticeHour, minute: 0, second: 0, of: dayBefore)
    else { return nil }
    guard let night = state.lockSleep?.schedule.occurrence(containing: at, calendar: calendar)
    else { return at }
    if night.end < lapse { return night.end }
    return night.start.addingTimeInterval(-3600)
  }
}
