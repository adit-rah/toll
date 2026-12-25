#if canImport(AlarmKit)
  import AlarmKit
  import AppIntents
  import Foundation
  import Synchronization

  /// iPhone's own Stop. It wakes the app without opening it, so that each morning the alarms are matched
  /// to where they are now and to whatever is over.
  public struct AlarmStopped: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Stop"

    private static let matching = Mutex<(@Sendable () async -> Void)?>(nil)

    /// The app gives what matches the alarms, first thing when it starts.
    public static func listen(_ match: @escaping @Sendable () async -> Void) {
      matching.withLock { $0 = match }
    }

    @Parameter(title: "Alarm") var alarm: String

    public init() {}
    init(alarm: String) { self.alarm = alarm }

    public func perform() async throws -> some IntentResult {
      if let id = UUID(uuidString: alarm) { try? AlarmManager.shared.stop(id: id) }
      // The app may still be starting. iPhone gives it a while, and the next opening does the rest.
      for _ in 0..<20 {
        if let match = Self.matching.withLock({ $0 }) {
          await match()
          break
        }
        try? await Task.sleep(for: .milliseconds(100))
      }
      return .result()
    }
  }
#endif
