@preconcurrency import DeviceActivity
import Foundation

/// Answers the phone test's setup page, which sets a timer to see whether the monitor wakes and can
/// write where the app reads. It locks nothing. Goes when the phone test goes.
enum PhoneTestWake {
  private static var folder: URL? {
    let named = Bundle.main.object(forInfoDictionaryKey: "TollAppGroup") as? String
    return FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: named ?? "group.com.advan.toll")?
      .appending(path: "phone-test")
  }

  /// True when the wake was the phone test's, so nothing else should act on it.
  static func took(_ name: DeviceActivityName) -> Bool {
    guard name.rawValue.hasPrefix("phonetest.") else { return false }
    add("monitor.woke", bootSession("boot-session-monitor"))
    return true
  }

  /// Every one of the lock's wakes, as iPhone made it: what it listed, and the clock beside a count
  /// that ignores the clock.
  static func saw(_ name: DeviceActivityName, _ edge: String) {
    let listed = DeviceActivityCenter().activities
    var spec = timespec()
    clock_gettime(CLOCK_MONOTONIC_RAW, &spec)
    let system = ProcessInfo.processInfo.operatingSystemVersion
    let same = bootSession("boot-session-wake").contains("same=1")
    add(
      "seen.wake",
      [
        "name=\(name.rawValue.prefix { $0 != "." })", "edge=\(edge)", "timers=\(listed.count)",
        "listed=\(listed.contains(name) ? 1 : 0)",
        "wallms=\(Int(Date().timeIntervalSince1970 * 1000))",
        "contms=\(spec.tv_sec * 1000 + spec.tv_nsec / 1_000_000)", "same=\(same ? 1 : 0)",
        "os=\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)",
        "tz=\(TimeZone.current.secondsFromGMT() / 60)",
      ])
  }

  /// Whether an extension may read the boot session id and the raw counter. The id is kept to
  /// compare and never written where it's shared.
  private static func bootSession(_ name: String) -> [String] {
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
    if idError == 0, let folder {
      let file = folder.appending(path: name)
      let now = Data(bytes)
      same = (try? Data(contentsOf: file)).map { $0 == now ? "same=1" : "same=0" }
      try? now.write(to: file, options: .atomic)
    }
    var spec = timespec()
    let counterError = clock_gettime(CLOCK_MONOTONIC_RAW, &spec) == 0 ? 0 : errno
    return ["idError=\(idError)", "counterError=\(counterError)"] + [same].compactMap { $0 }
  }

  private static func add(_ kind: String, _ pairs: [String]) {
    guard let folder else { return }
    let line = ([Date().formatted(.iso8601), kind] + pairs).joined(separator: " ") + "\n"
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = open(
      folder.appending(path: "entries.txt").path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
    guard file >= 0 else { return }
    defer { close(file) }
    _ = line.withCString { write(file, $0, strlen($0)) }
  }
}
