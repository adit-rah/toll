#if os(iOS)
  // The kernel's own name for this program is a global variable there.
  @preconcurrency import Darwin
  import Foundation
  import Opening

  /// This run of the app. The first thing the app does is ask for it, before any other file is touched
  /// and before anything of the app is made.
  public enum ThisOpening {
    public static let watch: OpeningWatch = {
      let watch = OpeningWatch(
        InTime(NoteFile(url: URL.applicationSupportDirectory.appending(path: "opening"))),
        build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
      // iPhone may get an app ready before anyone taps it, as if it were in front.
      let isGettingReady = ProcessInfo.processInfo.environment["ActivePrewarm"] == "1"
      if !isGettingReady, isInFront { watch.seen(at: Date()) }
      return watch
    }()

    /// Again when iPhone hands over to the app, which it may do long after it got the app ready.
    public static func lookAgain() {
      if isInFront { watch.seen(at: Date()) }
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
