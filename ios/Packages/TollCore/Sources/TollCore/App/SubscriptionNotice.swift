import Foundation

/// A day before Monthly's grace after its renewal date runs out (D163): one notification that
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
    let at = lapse.addingTimeInterval(-TimeInterval(config.subscription.noticeHours * 3600))
    guard at > now else { return [] }
    return [
      LocalNotice(
        at: at, title: Copy.Plans.noticeTitle,
        body: Copy.Plans.noticeBody(
          day: Copy.Plans.day(lapse, calendar: calendar), time: Copy.time(lapse, in: calendar)),
        kind: kind)
    ]
  }
}
