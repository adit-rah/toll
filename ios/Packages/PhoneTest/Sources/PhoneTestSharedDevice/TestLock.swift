#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import FamilyControls
  import Foundation
  @preconcurrency import ManagedSettings
  import PhoneTest

  /// A lock of the chosen apps, in a store of its own. No lock is put up before the timer that ends
  /// it, at most 15 minutes on, is running. The monitor extension reads the same files and names
  /// (ios/Monitor/PhoneTestWake.swift), so change both together.
  public enum TestLock {
    public enum Kind: String, Codable, Sendable { case plain, five, update }

    public struct Pending: Codable, Sendable {
      public var kind: Kind
      /// When it ends, whatever else happens.
      public var due: Date
      public var install: String
      public var boot: Int
      /// For five: locked again already, or never unlocked.
      public var relocked: Bool
    }

    /// The shortest interval iPhone times.
    static let length: TimeInterval = 900
    static let activity = DeviceActivityName("phonetest.lock")

    private static var store: ManagedSettingsStore {
      ManagedSettingsStore(named: .init("phonetest"))
    }

    public static var selection: FamilyActivitySelection {
      get {
        Journal.kept(FamilyActivitySelection.self, as: "selection")
          ?? FamilyActivitySelection(includeEntireCategory: true)
      }
      set { Journal.keep(newValue, as: "selection") }
    }

    public static var isLocked: Bool {
      store.shield.applications?.isEmpty == false || store.shield.applicationCategories != nil
    }

    public static var pending: Pending? { Journal.kept(Pending.self, as: "pending") }

    public static var hasChoice: Bool {
      !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty
    }

    private static func shield() {
      let chosen = selection
      store.shield.applications =
        chosen.applicationTokens.isEmpty ? nil : chosen.applicationTokens
      store.shield.applicationCategories =
        chosen.categoryTokens.isEmpty ? nil : .specific(chosen.categoryTokens)
    }

    public static func lock(_ kind: Kind = .plain) throws {
      try start(kind, relocked: true)
      shield()
    }

    /// Locked again by the timer's warning, 10 minutes before its end.
    public static func unlockForFiveMinutes() throws {
      try start(.five, relocked: false)
      store.clearAllSettings()
    }

    private static func start(_ kind: Kind, relocked: Bool) throws {
      let next = Pending(
        kind: kind, due: Date().addingTimeInterval(length), install: Phone.install,
        boot: Phone.bootTime, relocked: relocked)
      DeviceActivityCenter().stopMonitoring([activity])
      Journal.keep(next, as: "pending")
      do {
        try arm(next)
      } catch {
        endAll()
        throw error
      }
    }

    private static func arm(_ pending: Pending) throws {
      let calendar = Calendar.current
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      try DeviceActivityCenter().startMonitoring(
        activity,
        during: DeviceActivitySchedule(
          intervalStart: calendar.dateComponents(
            parts, from: pending.due.addingTimeInterval(-length)),
          intervalEnd: calendar.dateComponents(parts, from: pending.due), repeats: false,
          warningTime: pending.relocked ? nil : DateComponents(minute: 10)))
    }

    /// The one way out of every test lock. The records stay.
    public static func endAll() {
      Journal.keep(Pending?.none, as: "pending")
      store.clearAllSettings()
      DeviceActivityCenter().stopMonitoring([activity])
    }

    /// Run whenever the app is looked at: ends a lock that's over, and starts its timer again if
    /// something else in the app stopped it.
    public static func look() {
      let now = Date()
      guard var current = pending else {
        if isLocked { store.clearAllSettings() }
        return
      }
      if current.kind == .five && !current.relocked
        && now > current.due.addingTimeInterval(TimeInterval(Limits.lateSeconds) - 600)
      {
        Journal.add("five.missed")
        current.relocked = true
        Journal.keep(current, as: "pending")
        shield()
      }
      let over = Int(now.timeIntervalSince(current.due))
      if current.kind == .update {
        Journal.add(
          "update.opened",
          [
            "running": over < 0 ? "1" : "0", "locked": isLocked ? "1" : "0",
            "updated": current.install == Phone.install ? "0" : "1", "over": "\(max(over, 0))",
          ])
      }
      if over >= 0 {
        endAll()
      } else if !DeviceActivityCenter().activities.contains(activity) {
        do { try arm(current) } catch { endAll() }
      }
    }
  }
#endif
