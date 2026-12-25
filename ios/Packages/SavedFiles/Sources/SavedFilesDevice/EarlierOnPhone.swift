#if os(iOS)
  import BackgroundTasks
  import CoreLocation
  @preconcurrency import DeviceActivity
  import EarlierFiles
  import Foundation
  @preconcurrency import ManagedSettings
  import SavedFiles
  @preconcurrency import UserNotifications

  /// Takes down what the earlier app had set up with iPhone.
  public enum EarlierOnPhone {
    /// Whether the apps it locked have to be chosen again, because its files may have come here from
    /// another iPhone. Ask before `takeDownLock`.
    public static func needsAppsAgain() -> Bool {
      EarlierPhone.needsAppsAgain(
        setUpHere: Keychain().earlierSetUpHere,
        hasTimers: !DeviceActivityCenter().activities.isEmpty,
        holdsAppsShut: PhoneLocks.holdsAppsShut(EarlierNames.shields))
    }

    /// Its shields, and every timer that isn't the new lock's. The update ends the earlier lock, so this
    /// can run at any time, before the new lock begins or after.
    public static func takeDownLock() {
      PhoneLocks.clearShields(EarlierNames.shields)
      let center = DeviceActivityCenter()
      let old = center.activities.filter { timer in
        !Saved.lockTimers.contains { timer.rawValue.hasPrefix($0) }
      }
      if !old.isEmpty { center.stopMonitoring(old) }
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

    /// The places it watched. Only when no other code in the app has a monitor by this name: iPhone
    /// allows one at a time.
    public static func stopWatchingPlaces() async {
      let monitor = await CLMonitor(EarlierNames.places)
      for place in await monitor.identifiers { await monitor.remove(place) }
    }
  }
#endif
