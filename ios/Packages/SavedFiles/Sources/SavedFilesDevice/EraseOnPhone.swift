#if os(iOS)
  import AlarmKit
  import BackgroundTasks
  @preconcurrency import DeviceActivity
  import Foundation
  @preconcurrency import ManagedSettings
  import SavedFiles
  @preconcurrency import UserNotifications
  import WidgetKit

  /// Erases what's on this phone and with iPhone. The app hands in what only one part may do: the
  /// lock's own command, the places it watches and the box.
  public struct EraseOnPhone: ErasingPhone {
    /// The post office's side.
    public struct Box: Sendable {
      let close, finish, forget: @Sendable () async -> Bool

      public init(
        close: @escaping @Sendable () async -> Bool, finish: @escaping @Sendable () async -> Bool,
        forget: @escaping @Sendable () async -> Bool
      ) {
        self.close = close
        self.finish = finish
        self.forget = forget
      }
    }

    private let folders: Folders
    private let lock: @Sendable () async -> Void
    private let places: @Sendable () async -> Bool
    private let box: Box?

    /// `lock` sends the lock its own "delete everything". `places` stops watching every place, from
    /// the one object that may. No `box` is an app without friends.
    public init(
      folders: Folders, lock: @escaping @Sendable () async -> Void,
      places: @escaping @Sendable () async -> Bool, box: Box?
    ) {
      self.folders = folders
      self.lock = lock
      self.places = places
      self.box = box
    }

    public func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
      switch what {
      case .locks:
        await lock()
        return await openApps()
      case .box: return await closeBox()
      case .alarms: return Self.cancelAlarms()
      case .notifications: return await Self.removeNotifications()
      case .places: return await places()
      case .tasks:
        BGTaskScheduler.shared.cancelAllTaskRequests()
        return true
      case .files: return folders.erase()
      case .choices: return Self.forgetChoices()
      case .keychain: return Keychain().erase(keepingBox: keepingBox)
      case .widgets:
        WidgetCenter.shared.reloadAllTimelines()
        return true
      }
    }

    public func openApps() async -> Bool {
      func open() {
        PhoneLocks.clearShields(Saved.all.filter { $0.place == .shields })
        ManagedSettingsStore().clearAllSettings()
      }
      let center = DeviceActivityCenter()
      // Before the timers go, so apps are never locked without one, and after, in case one went off
      // in between.
      open()
      center.stopMonitoring()
      open()
      return center.activities.isEmpty
    }

    public func closeBox() async -> Bool { await box?.close() ?? true }
    public func finishClosingBox() async -> Bool { await box?.finish() ?? true }
    public func forgetClosingBox() async -> Bool { await box?.forget() ?? true }

    private static func cancelAlarms() -> Bool {
      guard let alarms = try? AlarmManager.shared.alarms else { return false }
      for alarm in alarms { try? AlarmManager.shared.cancel(id: alarm.id) }
      return (try? AlarmManager.shared.alarms)?.isEmpty == true
    }

    private static func removeNotifications() async -> Bool {
      let center = UNUserNotificationCenter.current()
      center.removeAllPendingNotificationRequests()
      center.removeAllDeliveredNotifications()
      center.setNotificationCategories([])
      try? await center.setBadgeCount(0)
      return await center.pendingNotificationRequests().isEmpty
    }

    private static func forgetChoices() -> Bool {
      guard let app = Bundle.main.bundleIdentifier else { return false }
      UserDefaults.standard.removePersistentDomain(forName: app)
      return UserDefaults.standard.persistentDomain(forName: app)?.isEmpty ?? true
    }
  }

  enum PhoneLocks {
    static func clearShields(_ shields: [Saved]) {
      for name in shields.compactMap(\.name.text) {
        ManagedSettingsStore(named: .init(name)).clearAllSettings()
      }
    }
  }
#endif
