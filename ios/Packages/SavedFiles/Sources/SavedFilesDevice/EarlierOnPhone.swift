#if os(iOS)
  import BackgroundTasks
  @preconcurrency import DeviceActivity
  import EarlierFiles
  import Foundation
  @preconcurrency import ManagedSettings
  import SavedFiles
  @preconcurrency import UserNotifications

  /// Takes down what the earlier app had set up with iPhone.
  public enum EarlierOnPhone {
    /// Whether the apps it locked have to be chosen again, because its files may have come here from
    /// another iPhone.
    public static func needsAppsAgain() -> Bool {
      EarlierPhone.needsAppsAgain(
        setUpHere: Keychain().earlierSetUpHere,
        hasTimers: !DeviceActivityCenter().activities.isEmpty,
        holdsAppsShut: PhoneLocks.holdsAppsShut(EarlierNames.shields))
    }

    /// Its reminders and its background task. Safe at every launch.
    public static func takeDownTheRest() async {
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: EarlierNames.task)
      let center = UNUserNotificationCenter.current()
      let isOld: @Sendable (String) -> Bool = { id in
        EarlierNames.reminders.contains { id.hasPrefix($0) }
      }
      let pending = await center.pendingNotificationRequests().map(\.identifier).filter(isOld)
      center.removePendingNotificationRequests(withIdentifiers: pending)
      let shown = await center.deliveredNotifications().map(\.request.identifier).filter(isOld)
      center.removeDeliveredNotifications(withIdentifiers: shown)
    }
  }
#endif
