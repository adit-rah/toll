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
    /// The post office's side. `close` is told whether to take the box over from another iPhone.
    /// Both erase this iPhone's own key to the box once it's known, unless Friends is on here again.
    public struct Box: Sendable {
      let close: @Sendable (Bool) async -> BoxAnswer
      let finish: @Sendable () async -> BoxAnswer
      let isHere: @Sendable () async -> Bool

      public init(
        close: @escaping @Sendable (Bool) async -> BoxAnswer,
        finish: @escaping @Sendable () async -> BoxAnswer,
        isHere: @escaping @Sendable () async -> Bool
      ) {
        self.close = close
        self.finish = finish
        self.isHere = isHere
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
        return openApps()
      case .box: return await closeBox(takingOver: false).isKnown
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

    public func lookAgain(keepingBox: Bool) async -> Set<Erased> {
      var left: Set<Erased> = []
      // First, so that nothing wakes after the files are gone.
      if !openApps() { left.insert(.locks) }
      if !folders.erase() { left.insert(.files) }
      if !Keychain().erase(keepingBox: keepingBox) { left.insert(.keychain) }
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

    public func closeBox(takingOver: Bool) async -> BoxAnswer {
      forgetting(await box?.close(takingOver) ?? .closed)
    }
    public func finishClosingBox() async -> BoxAnswer {
      forgetting(await box?.finish() ?? .closed)
    }
    public func hasFriends() async -> Bool { await box?.isHere() ?? false }

    /// That a box was closed is told to no one once no keys are left. If it can't go now it's harmless.
    private func forgetting(_ answer: BoxAnswer) -> BoxAnswer {
      if answer.isKnown { Keychain().forgetClosedBox() }
      return answer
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
