#if canImport(AppIntents) && os(iOS)
  import AppIntents
  import WidgetRules

  /// A widget's button. iPhone runs this kind of intent in the app's own process, starting the app
  /// behind if it has to, and the app's process is the only one that may ask the lock.
  public struct TapIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Widget button"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Button") public var tap: String

    public init() {}

    public init(_ tap: WidgetTap) {
      self.tap = tap.text
    }

    public func perform() async throws -> some IntentResult {
      await WidgetButtons.perform(tap)
      return .result()
    }
  }

  /// So the app and the extension both find the intent in this package.
  public struct WidgetsIntents: AppIntentsPackage {}
#endif
