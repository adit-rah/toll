#if os(iOS)
  // The kernel's own name for this program is a global variable there.
  @preconcurrency import Darwin
  import Foundation
  import Opening

  /// This run of the app. The first thing the app does is ask for it, before any other file is touched
  /// and before anything of the app is made.
  public enum ThisOpening {
    /// How this program came to run, as it was at its first line: iPhone takes its own word for it back.
    public struct Start: Sendable {
      /// iPhone got it ready before anyone tapped it, as if it were in front.
      public let isAhead: Bool
      /// How many seconds it had been running. Nil when iPhone doesn't say. It goes by the clock that
      /// people can set.
      public let age: TimeInterval?
      /// Its first line, by a clock that nobody can.
      public let at: ContinuousClock.Instant
    }
    public static let start = Start(
      isAhead: ProcessInfo.processInfo.environment["ActivePrewarm"] == "1",
      age: began.map { Date().timeIntervalSince($0) }, at: .now)

    public static let watch: OpeningWatch = {
      let watch = OpeningWatch(
        InTime(NoteFile(url: URL.applicationSupportDirectory.appending(path: "opening"))),
        build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
      if !start.isAhead, isInFront { watch.seen(at: Date()) }
      return watch
    }()

    /// Again when iPhone hands over to the app, which it may do long after it got the app ready.
    public static func lookAgain() {
      if isInFront { watch.seen(at: Date()) }
    }

    private static var began: Date? {
      var (info, size) = (kinfo_proc(), MemoryLayout<kinfo_proc>.stride)
      var asked = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
      guard sysctl(&asked, UInt32(asked.count), &info, &size, nil, 0) == 0, size > 0 else {
        return nil
      }
      let time = info.kp_proc.p_starttime
      return Date(
        timeIntervalSince1970: TimeInterval(time.tv_sec) + TimeInterval(time.tv_usec) / 1_000_000)
    }

    /// Whether iPhone runs this program as the app someone is looking at. The app's own state can't say
    /// yet: it reads as in the back until the first page is there. False when iPhone doesn't say.
    private static var isInFront: Bool {
      var policy = task_category_policy()
      let size = MemoryLayout<task_category_policy>.size / MemoryLayout<integer_t>.size
      var count = mach_msg_type_number_t(size)
      var isDefault: boolean_t = 0
      let answer = withUnsafeMutablePointer(to: &policy) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: size) {
          task_policy_get(
            mach_task_self_, task_policy_flavor_t(TASK_CATEGORY_POLICY), $0, &count, &isDefault)
        }
      }
      return answer == KERN_SUCCESS && isDefault == 0 && policy.role == TASK_FOREGROUND_APPLICATION
    }
  }
#endif
