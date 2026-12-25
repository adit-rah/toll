#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import FamilyControls
  import Foundation
  import LockRules
  @preconcurrency import ManagedSettings
  import OSLog

  struct AppleScreenTime: ScreenTime {
    private let log = Logger(subsystem: "com.advan.toll", category: "lock")

    func access() -> Access {
      switch AuthorizationCenter.shared.authorizationStatus {
      case .notDetermined: .notAsked
      case .denied: .off
      // The second also lets an app read what's used. This one never asks for it.
      case .approved, .approvedWithDataAccess: .allowed
      @unknown default: .off
      }
    }

    func timers() -> [String] { DeviceActivityCenter().activities.map(\.rawValue) }

    func start(_ name: String, _ hours: TimerHours) -> Bool {
      let schedule = DeviceActivitySchedule(
        intervalStart: hours.start, intervalEnd: hours.end, repeats: hours.repeats,
        warningTime: hours.warning.map { DateComponents(hour: $0 / 60, minute: $0 % 60) })
      do {
        try DeviceActivityCenter().startMonitoring(DeviceActivityName(name), during: schedule)
        return true
      } catch {
        log.error("\(name, privacy: .public): \(error.localizedDescription, privacy: .public)")
        return false
      }
    }

    func stop(_ names: [String]) {
      DeviceActivityCenter().stopMonitoring(names.map { DeviceActivityName($0) })
    }

    func shut(_ shield: String, _ apps: AppChoice) {
      guard let chosen = Self.chosen(apps.data) else { return }
      let kept = Self.chosen(apps.keptOpen)
      let store = ManagedSettingsStore(named: .init(shield))
      let (names, sites) = (chosen.applicationTokens, chosen.webDomainTokens)
      let groups = chosen.categoryTokens
      store.shield.applications = names.isEmpty ? nil : names
      store.shield.webDomains = sites.isEmpty ? nil : sites
      store.shield.applicationCategories =
        groups.isEmpty ? nil : .specific(groups, except: kept?.applicationTokens ?? [])
      store.shield.webDomainCategories =
        groups.isEmpty ? nil : .specific(groups, except: kept?.webDomainTokens ?? [])
    }

    func open(_ shield: String) { ManagedSettingsStore(named: .init(shield)).clearAllSettings() }

    func isShut(_ shield: String) -> Bool {
      let shield = ManagedSettingsStore(named: .init(shield)).shield
      return shield.applications != nil || shield.applicationCategories != nil
        || shield.webDomains != nil
    }

    func canRead(_ apps: AppChoice) -> Bool {
      guard let chosen = Self.chosen(apps.data) else { return false }
      return AppChoice.count(chosen) > 0
    }

    private static func chosen(_ data: Data?) -> FamilyActivitySelection? {
      data.flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) }
    }
  }

  extension AppChoice {
    /// What came out of iPhone's own picker.
    public init(_ chosen: FamilyActivitySelection, keptOpen: FamilyActivitySelection? = nil) {
      self.init(
        data: try? JSONEncoder().encode(chosen), count: Self.count(chosen),
        keptOpen: keptOpen.flatMap { try? JSONEncoder().encode($0) })
    }

    static func count(_ chosen: FamilyActivitySelection) -> Int {
      chosen.applicationTokens.count + chosen.webDomainTokens.count + chosen.categoryTokens.count
    }
  }
#endif
