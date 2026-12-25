#if os(iOS)
  @preconcurrency import DeviceActivity
  import Foundation
  import LockRules
  @preconcurrency import ManagedSettings
  import OSLog
  import Promises

  struct AppleScreenTime: ScreenTime {
    private let log = Logger(subsystem: "com.advan.toll", category: "lock")

    func timers() -> [String] { DeviceActivityCenter().activities.map(\.rawValue) }

    func start(_ name: String, _ hours: TimerHours) -> Bool {
      let schedule = DeviceActivitySchedule(
        intervalStart: hours.start, intervalEnd: hours.end, repeats: hours.repeats,
        warningTime: hours.warning.map { DateComponents(hour: $0 / 60, minute: $0 % 60) })
      do {
        try DeviceActivityCenter().startMonitoring(DeviceActivityName(name), during: schedule)
        return true
      } catch {
        let kind = name.prefix { $0 != "." }
        log.error("\(kind, privacy: .public): \(error.localizedDescription, privacy: .public)")
        return false
      }
    }

    func stop(_ names: [String]) {
      DeviceActivityCenter().stopMonitoring(names.map { DeviceActivityName($0) })
    }

    func shut(_ shield: String, _ apps: AppChoice) {
      guard let chosen = ChosenApps(apps.data) else { return }
      let kept = ChosenApps(apps.keptOpen)
      let store = ManagedSettingsStore(named: .init(shield))
      let groups = chosen.groups
      store.shield.applications = chosen.apps.isEmpty ? nil : chosen.apps
      store.shield.webDomains = chosen.sites.isEmpty ? nil : chosen.sites
      store.shield.applicationCategories =
        groups.isEmpty ? nil : .specific(groups, except: kept?.apps ?? [])
      store.shield.webDomainCategories =
        groups.isEmpty ? nil : .specific(groups, except: kept?.sites ?? [])
    }

    func open(_ shield: String) { ManagedSettingsStore(named: .init(shield)).clearAllSettings() }

    func isShut(_ shield: String) -> Bool {
      let shield = ManagedSettingsStore(named: .init(shield)).shield
      return shield.applications != nil || shield.applicationCategories != nil
        || shield.webDomains != nil
    }

    func canRead(_ apps: AppChoice) -> Bool { ChosenApps(apps.data).map { $0.count > 0 } ?? false }
  }
#endif
