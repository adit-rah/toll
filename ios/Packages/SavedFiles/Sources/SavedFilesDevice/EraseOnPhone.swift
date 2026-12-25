#if os(iOS)
  import AlarmKit
  @preconcurrency import BackgroundTasks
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

    /// The places watched, from the one object that may watch them.
    public struct Places: Sendable {
      public let stopAll: @Sendable () async -> Bool
      let names: @Sendable () async -> [String]?
      let stop: @Sendable ([String]) async -> Bool

      public init(
        stopAll: @escaping @Sendable () async -> Bool,
        names: @escaping @Sendable () async -> [String]?,
        stop: @escaping @Sendable ([String]) async -> Bool
      ) {
        self.stopAll = stopAll
        self.names = names
        self.stop = stop
      }
    }

    private let folders: Folders
    private let lock: @Sendable () async -> Void
    private let places: Places
    private let box: Box?

    /// `lock` sends the lock its own "delete everything". No `box` is an app without friends.
    public init(
      folders: Folders, lock: @escaping @Sendable () async -> Void, places: Places, box: Box?
    ) {
      self.folders = folders
      self.lock = lock
      self.places = places
      self.box = box
    }

    public func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
      switch what {
      case .locks:
        // Apps first: whatever the lock's part does, or doesn't finish, they're open.
        _ = openApps()
        await lock()
        return openApps()
      case .box: return await closeBox()
      case .alarms: return Self.cancelAlarms()
      case .notifications: return await Self.removeNotifications()
      case .places: return await places.stopAll()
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

    public func names(of what: Erased) async -> [String]? {
      switch what {
      case .notifications:
        let center = UNUserNotificationCenter.current()
        let waiting = await center.pendingNotificationRequests().map(\.identifier)
        return waiting + (await center.deliveredNotifications().map(\.request.identifier))
      case .places: return await places.names()
      case .tasks: return await BGTaskScheduler.shared.pendingTaskRequests().map(\.identifier)
      case .locks, .box, .alarms, .files, .choices, .keychain, .widgets: return nil
      }
    }

    public func erase(_ what: Erased, named: [String]) async -> Bool {
      switch what {
      case .notifications:
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: named)
        center.removeDeliveredNotifications(withIdentifiers: named)
        return await center.pendingNotificationRequests().allSatisfy {
          !named.contains($0.identifier)
        }
      case .places: return await places.stop(named)
      case .tasks:
        for name in named { BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: name) }
        return true
      case .locks, .box, .alarms, .files, .choices, .keychain, .widgets:
        return false
      }
    }

    public func lookAgain(keepingBox: Bool) async -> Set<Erased> {
      var left: Set<Erased> = []
      // First, so that nothing wakes after the files are gone.
      if !openApps() { left.insert(.locks) }
      if !folders.erase() { left.insert(.files) }
      if !Keychain().erase(keepingBox: keepingBox) { left.insert(.keychain) }
      return left
    }

    /// Takes every shield off and does nothing else.
    public static func openShields() {
      PhoneLocks.clearShields(Saved.shieldNames)
      ManagedSettingsStore().clearAllSettings()
    }

    /// Clears what holds apps shut and stops every timer, without asking the lock: by now its file is
    /// gone, and it would write a new one.
    private func openApps() -> Bool {
      let center = DeviceActivityCenter()
      // Before the timers go, so apps are never locked without one, and after, in case one went off
      // in between.
      Self.openShields()
      center.stopMonitoring()
      Self.openShields()
      return center.activities.isEmpty && !PhoneLocks.holdsAppsShut(Saved.shieldNames)
    }

    public func closeBox() async -> Bool { await box?.close() ?? true }
    public func finishClosingBox() async -> Bool {
      guard await box?.finish() ?? true else { return false }
      return Keychain().forgetClosedBox()
    }
    public func forgetClosingBox() async -> Bool {
      guard await box?.forget() ?? true else { return false }
      return Keychain().forgetClosedBox()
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
