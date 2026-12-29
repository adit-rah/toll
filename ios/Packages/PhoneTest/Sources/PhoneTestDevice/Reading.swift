#if os(iOS)
  import FamilyControls
  import Foundation
  import ManagedSettings
  import PhoneTest
  import PhoneTestSharedDevice

  /// What's read each time the app comes to the front, with nobody asked.
  enum Reading {
    /// The names the lock puts its shields under (`PhoneLock.shield`).
    private static let shields = ["lock"] + (1..<20).map { "lock.\($0)" }

    static func shut() -> (shields: Int, apps: Int) {
      var count = 0
      var apps = 0
      for name in shields {
        let shield = ManagedSettingsStore(named: .init(name)).shield
        if shield.applications != nil || shield.applicationCategories != nil {
          count += 1
          apps += shield.applications?.count ?? 0
        }
      }
      return (count, apps)
    }

    /// Screen Time takes its time over nineteen shields, and a page may be on its way.
    static func note() async {
      await withCheckedContinuation { done in
        DispatchQueue(label: "phone test", qos: .utility).async {
          noteNow()
          done.resume()
        }
      }
    }

    private static func noteNow() {
      let boot = bootSession()
      let last = Journal.kept(String.self, as: "last-boot")
      Journal.keep(boot, as: "last-boot")
      var spec = timespec()
      clock_gettime(CLOCK_MONOTONIC_RAW, &spec)
      let system = ProcessInfo.processInfo.operatingSystemVersion
      let read = shut()
      Journal.add(
        "seen.app",
        [
          "wallms": "\(Int(Date().timeIntervalSince1970 * 1000))",
          "contms": "\(spec.tv_sec * 1000 + spec.tv_nsec / 1_000_000)",
          "same": boot == last ? "1" : "0",
          "os": "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)",
          "tz": "\(TimeZone.current.secondsFromGMT() / 60)",
          "access": AuthorizationCenter.shared.authorizationStatus == .approved ? "1" : "0",
          "shut": "\(read.shields)", "apps": "\(read.apps)",
        ])
    }

    /// Kept to compare and never shared.
    private static func bootSession() -> String {
      var size = 0
      guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0 else { return "" }
      var bytes = [UInt8](repeating: 0, count: size)
      guard sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) == 0 else { return "" }
      return Data(bytes).base64EncodedString()
    }
  }
#endif
