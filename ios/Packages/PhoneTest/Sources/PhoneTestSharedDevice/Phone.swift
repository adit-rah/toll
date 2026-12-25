#if os(iOS)
  import Foundation
  import PhoneTest

  /// Facts about this run that an entry can carry. Nothing that names the phone or its owner.
  public enum Phone {
    public static var model: String {
      var info = utsname()
      uname(&info)
      return withUnsafeBytes(of: &info.machine) { bytes in
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
      }
    }

    public static var system: String {
      let version = ProcessInfo.processInfo.operatingSystemVersion
      return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    /// Eight letters of the folder iPhone installed the app into, which is new at every install,
    /// with or without a new version number.
    public static var install: String {
      let parts = Bundle.main.bundleURL.pathComponents
      guard let app = parts.firstIndex(where: { $0.hasSuffix(".app") }), app > 0 else { return "?" }
      return String(parts[app - 1].prefix(8))
    }

    /// How long this process has been running: seconds old means the app was not open.
    public static var age: TimeInterval {
      var info = kinfo_proc()
      var size = MemoryLayout<kinfo_proc>.stride
      var query = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
      guard sysctl(&query, 4, &info, &size, nil, 0) == 0 else { return .infinity }
      let start = info.kp_proc.p_un.__p_starttime
      return Date().timeIntervalSince1970 - TimeInterval(start.tv_sec)
    }

    /// When iPhone last started, by its own clock.
    public static var bootTime: Int {
      var time = timeval()
      var size = MemoryLayout<timeval>.stride
      return sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0 ? Int(time.tv_sec) : 0
    }

    private struct Boot: Codable {
      var time: Int
      var count: Int
    }

    /// Counts restarts. The kernel's boot time moves a little when the clock is corrected.
    public static var boot: Int {
      let now = bootTime
      let last = Journal.kept(Boot.self, as: "boot")
      if let last, abs(last.time - now) <= 120 { return last.count }
      let count = (last?.count ?? 0) + 1
      Journal.keep(Boot(time: now, count: count), as: "boot")
      return count
    }

    /// Which extensions this build holds.
    public static var extensions: Set<ExtensionKind> {
      let folders = [
        Bundle.main.builtInPlugInsURL, Bundle.main.bundleURL.appending(path: "Extensions"),
      ]
      let bundles = folders.compactMap { $0 }.flatMap {
        (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil))
          ?? []
      }
      return Set(
        bundles.compactMap { url in
          let info = Bundle(url: url)?.infoDictionary
          let point =
            (info?["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"]
            ?? (info?["EXAppExtensionAttributes"] as? [String: Any])?["EXExtensionPointIdentifier"]
          return (point as? String).flatMap(ExtensionKind.init)
        })
    }
  }
#endif
