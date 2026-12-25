#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import FamilyControls
  import Foundation
  @preconcurrency import ManagedSettings
  import PhoneTest

  /// A lock of the chosen apps, in a store of its own, and the timers that wake to end it.
  public enum TestLock {
    public enum Timer: String, Codable, Sendable {
      /// Unlocked for 5 minutes, to be locked again.
      case five
      /// Locked until a time, to be unlocked.
      case update

      public var activity: DeviceActivityName { DeviceActivityName("phonetest.\(rawValue)") }
    }

    public struct Pending: Codable, Sendable {
      public var due: Date
      public var install: String
      public var boot: Int
    }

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

    public static func lock() {
      let chosen = selection
      store.shield.applications =
        chosen.applicationTokens.isEmpty ? nil : chosen.applicationTokens
      store.shield.applicationCategories =
        chosen.categoryTokens.isEmpty ? nil : .specific(chosen.categoryTokens)
    }

    public static func unlock() { store.clearAllSettings() }

    public static func pending(_ timer: Timer) -> Pending? {
      Journal.kept(Pending.self, as: timer.rawValue)
    }

    public static func finish(_ timer: Timer) {
      Journal.keep(Pending?.none, as: timer.rawValue)
      DeviceActivityCenter().stopMonitoring([timer.activity])
    }

    /// The 5 minutes are the warning of a 15-minute interval, the shortest iPhone allows.
    public static func unlockForFiveMinutes() throws {
      try start(.five, due: Date().addingTimeInterval(300), length: 900, warning: 10)
      unlock()
    }

    public static func lock(minutes: Int) throws {
      let length = TimeInterval(minutes * 60)
      try start(.update, due: Date().addingTimeInterval(length), length: length, warning: nil)
      lock()
    }

    private static func start(_ timer: Timer, due: Date, length: TimeInterval, warning: Int?) throws
    {
      let calendar = Calendar.current
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      let now = Date()
      try DeviceActivityCenter().startMonitoring(
        timer.activity,
        during: DeviceActivitySchedule(
          intervalStart: calendar.dateComponents(parts, from: now),
          intervalEnd: calendar.dateComponents(parts, from: now.addingTimeInterval(length)),
          repeats: false, warningTime: warning.map { DateComponents(minute: $0) }))
      Journal.keep(Pending(due: due, install: Phone.install, boot: Phone.boot), as: timer.rawValue)
    }

    /// Writes down what a lock looks like each time the app is looked at.
    public static func look() {
      let now = Date()
      if let five = pending(.five),
        now.timeIntervalSince(five.due) > TimeInterval(Limits.lateSeconds)
      {
        Journal.add("five.missed")
        finish(.five)
        lock()
      }
      if let update = pending(.update) {
        let over = Int(now.timeIntervalSince(update.due))
        Journal.add(
          "update.opened",
          [
            "running": over < 0 ? "1" : "0", "locked": isLocked ? "1" : "0",
            "updated": update.install == Phone.install ? "0" : "1", "over": "\(max(over, 0))",
          ])
        if over >= 0 && !isLocked { finish(.update) }
      }
    }
  }
#endif
