#if os(iOS)
  import AlarmKit
  import AppIntents
  import Foundation
  import PhoneTestSharedDevice
  import SwiftUI

  struct TestAlarmData: AlarmMetadata {}

  /// Runs when Stop is pressed, in the app's process, with the app closed or not. How long after
  /// the set time is the most the alarm can have been late.
  public struct StopTestAlarm: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Stop a test alarm"

    @Parameter(title: "Alarm") var alarm: String
    @Parameter(title: "Set for") var due: Date

    public init() {}

    init(alarm: String, due: Date) {
      self.alarm = alarm
      self.due = due
    }

    public func perform() async throws -> some IntentResult {
      Journal.add(
        "alarms.stopped",
        ["alarm": alarm, "after": "\(max(0, Int(Date().timeIntervalSince(due))))"])
      return .result()
    }
  }

  public struct PhoneTestIntents: AppIntentsPackage {
    public static var includedPackages: [any AppIntentsPackage.Type] {
      [PhoneTestSharedIntents.self]
    }
  }

  enum Alarms {
    static func set(_ dates: [Date]) async -> String {
      guard Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") != nil else {
        return "This build can't ask for alarms."
      }
      do {
        guard try await AlarmManager.shared.requestAuthorization() == .authorized else {
          return "Alarms aren't allowed. Turn them on in Settings."
        }
        for due in dates {
          let id = UUID()
          let name = String(id.uuidString.prefix(8))
          let attributes = AlarmAttributes<TestAlarmData>(
            presentation: AlarmPresentation(alert: .init(title: "Test alarm")),
            // The phone's own accent: AlarmKit requires one.
            tintColor: .accentColor)
          _ = try await AlarmManager.shared.schedule(
            id: id,
            configuration: .alarm(
              schedule: .fixed(due), attributes: attributes,
              stopIntent: StopTestAlarm(alarm: name, due: due), secondaryIntent: nil,
              sound: .default))
          Journal.add("alarms.set", ["alarm": name])
        }
        return "\(dates.count) set. Lock the phone."
      } catch {
        return "iPhone refused: \(error.localizedDescription)"
      }
    }

    static func cancelAll() {
      for alarm in (try? AlarmManager.shared.alarms) ?? [] {
        try? AlarmManager.shared.cancel(id: alarm.id)
      }
      Journal.add("alarms.cancelled")
    }
  }
#endif
