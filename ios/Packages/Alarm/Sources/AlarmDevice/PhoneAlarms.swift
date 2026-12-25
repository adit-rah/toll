#if canImport(AlarmKit)
  import Alarm
  import AlarmKit
  import AppIntents
  import Foundation
  import Promises
  import SwiftUI

  /// iPhone's own alarm. It rings with the phone on silent, and has iPhone's Stop button beside ours.
  public struct PhoneAlarms: AlarmClock {
    private struct Nothing: AlarmMetadata {}

    private let words: AlarmWords
    private let tint: (red: Double, green: Double, blue: Double)

    /// The app hands in the parts of its tint. No color is chosen here.
    public init(words: AlarmWords, tint: (red: Double, green: Double, blue: Double)) {
      self.words = words
      self.tint = tint
    }

    public func isAllowed() async -> Bool? {
      switch AlarmManager.shared.authorizationState {
      case .authorized: true
      case .notDetermined: nil
      default: false
      }
    }

    public func held() async -> [HeldAlarm]? {
      guard let alarms = try? AlarmManager.shared.alarms else { return nil }
      return alarms.map {
        HeldAlarm(
          id: $0.id, rings: $0.schedule.flatMap(Rings.init), isRinging: $0.state == .alerting)
      }
    }

    public func set(_ alarm: SetAlarm) async -> Bool {
      let up = AlarmButton(
        text: .init(stringLiteral: words.imUp.text),
        textColor: .init(red: tint.red, green: tint.green, blue: tint.blue),
        systemImageName: "sun.max")
      let alert = AlarmPresentation.Alert(
        title: .init(stringLiteral: words.timeToGetUp.text), secondaryButton: up,
        secondaryButtonBehavior: .custom)
      let attributes = AlarmAttributes<Nothing>(
        presentation: AlarmPresentation(alert: alert),
        tintColor: .init(red: tint.red, green: tint.green, blue: tint.blue))
      let configuration = AlarmManager.AlarmConfiguration.alarm(
        schedule: alarm.rings.schedule, attributes: attributes,
        secondaryIntent: ImUp(alarm: alarm.id.uuidString))
      return (try? await AlarmManager.shared.schedule(id: alarm.id, configuration: configuration))
        != nil
    }

    public func cancel(_ id: UUID) async {
      try? AlarmManager.shared.cancel(id: id)
    }

    /// Asks once. After that iPhone gives the same answer without asking.
    public static func ask() async -> Bool {
      (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    }
  }

  /// "I’m up": it stops the alarm and opens the app, which hears of it in `ups` and tells the lock. The
  /// alarm has stopped by then, whatever the lock does.
  public struct ImUp: LiveActivityIntent {
    public static let title: LocalizedStringResource = "I’m up"
    public static let openAppWhenRun = true

    /// Each tap, kept until someone listens, so one that starts the app isn't lost.
    public static let (ups, up) = AsyncStream.makeStream(of: Void.self)

    @Parameter(title: "Alarm") var alarm: String

    public init() {}
    init(alarm: String) { self.alarm = alarm }

    public func perform() async throws -> some IntentResult {
      // Said first: stopping fails when the alarm is already gone, and they're up all the same.
      Self.up.yield()
      if let id = UUID(uuidString: alarm) { try? AlarmManager.shared.stop(id: id) }
      return .result()
    }
  }
#endif
