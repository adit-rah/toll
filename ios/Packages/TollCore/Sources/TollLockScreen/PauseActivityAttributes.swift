#if canImport(ActivityKit) && os(iOS)
  import ActivityKit
  import TollCore

  /// The pause's Live Activity as iOS keeps it (D159). Shared by the app, which starts and ends
  /// it, and the widget extension, which draws it: iOS matches the two by this type. What it says
  /// is TollCore's `PauseActivity`; no push token is ever asked for, so it changes only when the
  /// app runs.
  public struct PauseActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
      public var pause: PauseActivity

      public init(pause: PauseActivity) {
        self.pause = pause
      }
    }

    /// The pause's id, fixed for the activity's life.
    public var pause: String

    public init(pause: String) {
      self.pause = pause
    }
  }
#endif

/// The Lock Screen widget's kind: the app asks iOS to reload it by this name, and the widget
/// extension declares it. Renaming it strands widgets people have placed.
public enum TonightWidgetKind {
  public static let name = "com.advan.toll.tonight"
}
