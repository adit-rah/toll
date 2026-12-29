#if canImport(AppIntents) && os(iOS)
  import AppIntents
  import Promises
  import WidgetRules
  import Words

  /// "Lock now" for Siri and Shortcuts, which is how Sleep Focus and plugging in reach it too. Like a
  /// widget's button it runs in the app's own process.
  public struct LockNowIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Lock now"
    public static let supportedModes: IntentModes = .background

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
      let said = await WidgetButtons.lock(from: .siri)
      let text = said ?? WidgetWords(name: .current).openToCheck.text
      return .result(dialog: IntentDialog(stringLiteral: text))
    }
  }

  /// "Lock now" under a friend's "Go to bed". It does what the Friends page does.
  public struct BedIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Lock now"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Friend") public var friend: String

    public init() {}

    public init(_ friend: UUID) {
      self.friend = friend.uuidString
    }

    public func perform() async throws -> some IntentResult {
      if let id = UUID(uuidString: friend) { await WidgetButtons.goToBed(asked: id) }
      return .result()
    }
  }

  /// The same from Control Center, the Action button and a Watch, where nothing is said back.
  public struct ControlLockIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Lock now"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .background

    public init() {}

    public func perform() async throws -> some IntentResult {
      _ = await WidgetButtons.lock(from: .controlCenter)
      return .result()
    }
  }

  /// "Badly". It's written down as the app's page writes it, and the app opens at the plan for today.
  public struct BadlyIntent: AppIntent {
    public static let title: LocalizedStringResource = "Widget button"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .foreground

    public init() {}

    public func perform() async throws -> some IntentResult {
      await WidgetButtons.perform(WidgetTap.sleptBadly.text)
      if let page = WidgetTap.sleptBadly.thenOpens { await WidgetButtons.open(page) }
      return .result()
    }
  }

  /// Opens the app at the page for someone awake.
  public struct CantSleepIntent: AppIntent {
    public static let title: LocalizedStringResource = "Can’t sleep"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .foreground

    public init() {}

    public func perform() async throws -> some IntentResult {
      await WidgetButtons.open(PageID("cant-sleep"))
      return .result()
    }
  }
#endif
