@preconcurrency import DeviceActivity
@preconcurrency import FamilyControls
import Foundation
@preconcurrency import ManagedSettings
import TollCore
import os

/// Ends the phone test's locks, which are in a store of their own, and writes down that it did. The
/// files and names are the ones in `TestLock` (ios/Packages/PhoneTest), which says how a lock is
/// certain to end: change both together. Goes when the phone test goes.
enum PhoneTestWake {
  enum Phase { case start, warning, end }

  private struct Pending: Codable {
    var kind: String
    var due: Date
    var install: String
    var boot: Int
    var relocked: Bool
  }

  private static let activity = DeviceActivityName("phonetest.lock")
  private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init("phonetest")) }
  private static var folder: URL { AppGroup.containerURL.appending(path: "phone-test") }
  private static var pendingFile: URL { folder.appending(path: "pending.json") }

  /// True when the wake was the phone test's, so nothing else should act on it.
  static func took(_ name: DeviceActivityName, _ phase: Phase) -> Bool {
    guard name.rawValue.hasPrefix("phonetest.") else { return false }
    if name != activity {
      if phase == .start { add("monitor.woke", bootSession()) }
    } else if phase != .start {
      add("memory.woke")
      act(phase)
      add("memory.done", ["freeKB=\(os_proc_available_memory() / 1024)"])
    }
    return true
  }

  /// After every other wake: ends a lock that's over, and starts its timer again if it was stopped.
  static func keep() {
    guard let pending else { return }
    if isOver(pending) {
      finish(pending)
    } else if !DeviceActivityCenter().activities.contains(activity) {
      arm(pending)
    }
  }

  private static func act(_ phase: Phase) {
    guard var pending else { return store.clearAllSettings() }
    if phase == .warning, pending.kind == "five", !pending.relocked {
      shield()
      pending.relocked = true
      try? JSONEncoder().encode(pending).write(to: pendingFile, options: .atomic)
      // Due 10 minutes after the 5 minutes were up.
      let late = Int(Date().timeIntervalSince(pending.due) + 600)
      let restarted = abs(bootTime - pending.boot) > 120
      add("five.locked", ["late=\(late)", "restarted=\(restarted ? 1 : 0)"])
    } else if phase == .end {
      // An end before its time means the timer was stopped, not that it ran out.
      let early = Date() < pending.due.addingTimeInterval(-60)
      if early && !isOver(pending) { arm(pending) } else { finish(pending) }
    }
  }

  /// A due more than one lock away means the clock was moved back.
  private static func isOver(_ pending: Pending) -> Bool {
    Date() >= pending.due || pending.due.timeIntervalSinceNow > 960
  }

  private static func finish(_ pending: Pending) {
    store.clearAllSettings()
    try? FileManager.default.removeItem(at: pendingFile)
    let late = Int(min(max(0, Date().timeIntervalSince(pending.due)), 1e9))
    if pending.kind == "five" && !pending.relocked { add("five.missed") }
    add(pending.kind == "update" ? "update.unlocked" : "lock.ended", ["late=\(late)"])
  }

  private static var pending: Pending? {
    (try? Data(contentsOf: pendingFile)).flatMap {
      try? JSONDecoder().decode(Pending.self, from: $0)
    }
  }

  private static func shield() {
    let file = folder.appending(path: "selection.json")
    guard let data = try? Data(contentsOf: file),
      let chosen = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
    else { return }
    store.shield.applications = chosen.applicationTokens.isEmpty ? nil : chosen.applicationTokens
    store.shield.applicationCategories =
      chosen.categoryTokens.isEmpty ? nil : .specific(chosen.categoryTokens)
  }

  private static func arm(_ pending: Pending) {
    let calendar = Calendar.current
    let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
    do {
      try DeviceActivityCenter().startMonitoring(
        activity,
        during: DeviceActivitySchedule(
          intervalStart: calendar.dateComponents(
            parts, from: pending.due.addingTimeInterval(-900)),
          intervalEnd: calendar.dateComponents(parts, from: pending.due), repeats: false,
          warningTime: pending.relocked ? nil : DateComponents(minute: 10)))
    } catch {
      // Without a timer there is no lock.
      finish(pending)
    }
  }

  /// Whether an extension may read the boot session id and the raw counter. The id is kept to
  /// compare and never written where it's shared.
  private static func bootSession() -> [String] {
    var size = 0
    var idError: Int32 = 0
    var same: String?
    var bytes: [UInt8] = []
    if sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) != 0 {
      idError = errno
    } else {
      bytes = [UInt8](repeating: 0, count: size)
      if sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) != 0 { idError = errno }
    }
    if idError == 0 {
      let file = folder.appending(path: "boot-session-monitor")
      let now = Data(bytes)
      same = (try? Data(contentsOf: file)).map { $0 == now ? "same=1" : "same=0" }
      try? now.write(to: file, options: .atomic)
    }
    var spec = timespec()
    let counterError = clock_gettime(CLOCK_MONOTONIC_RAW, &spec) == 0 ? 0 : errno
    return ["idError=\(idError)", "counterError=\(counterError)"] + [same].compactMap { $0 }
  }

  private static var bootTime: Int {
    var time = timeval()
    var size = MemoryLayout<timeval>.stride
    return sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0 ? Int(time.tv_sec) : 0
  }

  private static func add(_ kind: String, _ pairs: [String] = []) {
    let line = ([Date().formatted(.iso8601), kind] + pairs).joined(separator: " ") + "\n"
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = open(
      folder.appending(path: "entries.txt").path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
    guard file >= 0 else { return }
    defer { close(file) }
    _ = line.withCString { write(file, $0, strlen($0)) }
  }
}
