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
    /// Whether its files came here from another iPhone.
    public static func isAnotherPhone() -> Bool {
      EarlierPhone.isAnother(
        setUpHere: Keychain().earlierSetUpHere,
        hasTimers: !DeviceActivityCenter().activities.isEmpty,
        holdsAppsShut: EarlierNames.shields.contains {
          ManagedSettingsStore(named: .init($0)).shield.applications != nil
            || ManagedSettingsStore(named: .init($0)).shield.applicationCategories != nil
        })
    }

    /// Its shields, and every timer that isn't the new lock's. Only once the new lock has saved what it
    /// took over and holds the same apps shut itself: until then these are the lock.
    public static func takeDownLock() {
      PhoneLocks.clearShields(Saved.all.filter { $0.place == .shields && $0.age != .now })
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
