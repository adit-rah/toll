#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import FamilyControls
  import Foundation
  @preconcurrency import ManagedSettings
  import PhoneTest

  /// A lock of the chosen apps, in a store of its own. No lock is put up before the timer that ends
  /// it, at most 15 minutes on, is running. The monitor extension reads the same files and names
  /// (ios/Monitor/PhoneTestWake.swift), so change both together.
  ///
  /// How one ends within 15 minutes:
  /// - The timer: the monitor wakes at the end, app closed or not. No network is involved, and no
  ///   lock starts until the monitor has been heard from on this install.
  /// - A tap on a locked app's button after the end lifts it (`PhoneTestTap`), and so does opening
  ///   this app, or any other wake of the monitor. These cover a timer iPhone didn't deliver, as
  ///   after being off at the end, or after the clock or the time zone was changed.
  /// - After a restart, before the first unlock, the monitor can't read when the lock ends, so it
  ///   lifts it.
  /// - After a reinstall, the app's first launch finds no lock on file and lifts it.
  /// - Deleted or offloaded during a lock, no code of ours is left. iPhone is expected to lift the
  ///   shields, and nothing here can make sure of it: the page says how to get out.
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

    public struct MonitorNotHeard: LocalizedError {
      public var errorDescription: String? { "Run “Is my iPhone set up right?” first." }
    }

    /// Written by the setup page when the monitor answered.
    public static func monitorHeard() { Journal.keep(Phone.install, as: "monitor-heard") }

    static var isMonitorHeard: Bool {
      Journal.kept(String.self, as: "monitor-heard") == Phone.install
    }

    /// One change at a time: the look at launch runs beside the buttons, and must not take a lock
    /// apart while it's being put up.
    private static let turn = NSRecursiveLock()

    public static func lock(_ kind: Kind = .plain) throws {
      try turn.withLock {
        try start(kind, relocked: true)
        shield()
      }
    }

    /// Locked again by the timer's warning, 10 minutes before its end.
    public static func unlockForFiveMinutes() throws {
      try turn.withLock {
        try start(.five, relocked: false)
        store.clearAllSettings()
      }
    }

    private static func start(_ kind: Kind, relocked: Bool) throws {
      guard isMonitorHeard else { throw MonitorNotHeard() }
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
      turn.withLock {
        Journal.keep(Pending?.none, as: "pending")
        store.clearAllSettings()
        DeviceActivityCenter().stopMonitoring([activity])
      }
    }

    /// Run whenever the app is looked at: ends a lock that's over, and starts its timer again if
    /// something else in the app stopped it.
    /// It waits on Screen Time and on files, so call it off the main thread.
    public static func look() {
      turn.withLock { lookNow() }
    }

    private static func lookNow() {
      let now = Date()
      // No lock on file, so nothing may be shielded: after a reinstall, this lifts what was left.
      guard var current = pending else { return store.clearAllSettings() }
      let isOver = now >= current.due || current.due.timeIntervalSince(now) > length + 60
      if !isOver && current.kind == .five && !current.relocked
        && now > current.due.addingTimeInterval(TimeInterval(Limits.lateSeconds) - 600)
      {
        Journal.add("five.missed")
        current.relocked = true
        Journal.keep(current, as: "pending")
        shield()
      }
      // Held within bounds: a damaged date must not trap.
      let over = Int(min(max(now.timeIntervalSince(current.due), -1e9), 1e9))
      if current.kind == .update {
        Journal.add(
          "update.opened",
          [
            "running": over < 0 ? "1" : "0", "locked": isLocked ? "1" : "0",
            "updated": current.install == Phone.install ? "0" : "1", "over": "\(max(over, 0))",
          ])
      }
      if isOver {
        endAll()
      } else if !DeviceActivityCenter().activities.contains(activity) {
        do { try arm(current) } catch { endAll() }
      }
    }
  }
#endif
