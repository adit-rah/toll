#if os(iOS)
  import AppIntents
  import Foundation
  import PhoneTest

  /// The widget's button. A `LiveActivityIntent` runs in the app's process, which holds Screen Time
  /// access; the widget has none.
  public struct LockFromWidget: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Lock the test apps"

    public init() {}

    public func perform() async throws -> some IntentResult {
      let closed = Phone.age < 5
      let boot = Phone.boot
      let last = Journal.entries().last { $0.kind == "widget.tap" }?.number("boot")
      try TestLock.lock()
      Journal.add(
        "widget.tap",
        [
          "locked": TestLock.isLocked ? "1" : "0", "closed": closed ? "1" : "0",
          "boot": "\(boot)", "restarted": last.map { $0 == boot ? "0" : "1" } ?? "0",
        ])
      return .result()
    }
  }

  public struct PhoneTestSharedIntents: AppIntentsPackage {}
#endif
