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
    /// The post office's side. Each is what `ErasingPhone` says of it.
    public struct Box: Sendable {
      let seen: @Sendable () async -> Set<String>?
      let close: @Sendable (Set<String>) async -> [String: BoxAnswer]
      let goOn: @Sendable (Set<String>) async -> [String: BoxAnswer]
      let letGo: @Sendable () async -> Bool

      public init(
        seen: @escaping @Sendable () async -> Set<String>?,
        close: @escaping @Sendable (Set<String>) async -> [String: BoxAnswer],
        goOn: @escaping @Sendable (Set<String>) async -> [String: BoxAnswer],
        letGo: @escaping @Sendable () async -> Bool
      ) {
        self.seen = seen
        self.close = close
        self.goOn = goOn
        self.letGo = letGo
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

    public func erase(_ what: Erased) async -> Bool {
      switch what {
      case .locks:
        await lock()
        return openApps()
      case .box: return true
      case .alarms: return Self.cancelAlarms()
      case .notifications: return await Self.removeNotifications()
      case .places: return await places()
      case .tasks:
        BGTaskScheduler.shared.cancelAllTaskRequests()
        return true
      case .files: return folders.erase()
      case .choices: return Self.forgetChoices()
      case .keychain: return Keychain().erase()
      case .widgets:
        WidgetCenter.shared.reloadAllTimelines()
        return true
      }
    }

    public func lookAgain() async -> Set<Erased> {
      var left: Set<Erased> = []
      // First, so that nothing wakes after the files are gone.
      if !openApps() { left.insert(.locks) }
      if !folders.erase() { left.insert(.files) }
      if !Keychain().erase() { left.insert(.keychain) }
      return left
    }

    /// Clears what holds apps shut and stops every timer, without asking the lock: by now its file is
    /// gone, and it would write a new one.
    private func openApps() -> Bool {
      func open() {
        PhoneLocks.clearShields(Saved.shieldNames)
        ManagedSettingsStore().clearAllSettings()
      }
      let center = DeviceActivityCenter()
      // Before the timers go, so apps are never locked without one, and after, in case one went off
      // in between.
      open()
      center.stopMonitoring()
      open()
      return center.activities.isEmpty && !PhoneLocks.holdsAppsShut(Saved.shieldNames)
    }

    public func boxes() async -> Set<String>? {
      guard let box else { return [] }
      return await box.seen()
    }
    public func close(_ boxes: Set<String>) async -> [String: BoxAnswer] {
      await box?.close(boxes) ?? [:]
    }
    public func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer] {
      await box?.goOn(boxes) ?? [:]
    }
    public func letGo() async -> Bool {
      guard await box?.letGo() ?? true else { return false }
      // That a box was closed is told to no one once no keys are left. If it can't go now it's harmless.
      Keychain().forgetClosedBox()
      return true
    }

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
    static func holdsAppsShut(_ names: [String]) -> Bool {
      names.contains { name in
        let shield = ManagedSettingsStore(named: .init(name)).shield
        return shield.applications != nil || shield.applicationCategories != nil
          || shield.webDomains != nil || shield.webDomainCategories != nil
      }
    }

    static func clearShields(_ names: [String]) {
      for name in names {
        ManagedSettingsStore(named: .init(name)).clearAllSettings()
      }
    }
  }
#endif
