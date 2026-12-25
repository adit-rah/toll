#if canImport(AlarmKit)
  import Alarm
  import AlarmKit
  import AppIntents
  import Foundation
  import Promises
  import SwiftUI
  import Synchronization

  /// iPhone's own alarm. It rings with the phone on silent, and has iPhone's Stop button beside ours.
  public struct PhoneAlarms: AlarmClock {
    private struct Nothing: AlarmMetadata {}

    private let words: AlarmWords
    private let tint: Parts
    private let onTint: Parts

    public typealias Parts = (red: Double, green: Double, blue: Double)

    /// The app hands in the parts of its colors: the button's, and its words'. None is chosen here.
    public init(words: AlarmWords, tint: Parts, onTint: Parts) {
      self.words = words
      self.tint = tint
      self.onTint = onTint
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
        textColor: .init(red: onTint.red, green: onTint.green, blue: onTint.blue),
        systemImageName: "sun.max")
      let alert = AlarmPresentation.Alert(
        title: .init(stringLiteral: words.timeToGetUp.text), secondaryButton: up,
        secondaryButtonBehavior: .custom)
      let attributes = AlarmAttributes<Nothing>(
        presentation: AlarmPresentation(alert: alert),
        tintColor: .init(red: tint.red, green: tint.green, blue: tint.blue))
      let configuration = AlarmManager.AlarmConfiguration.alarm(
        schedule: alarm.rings.schedule, attributes: attributes,
        stopIntent: AlarmStopped(alarm: alarm.id.uuidString),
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

  /// "I’m up": it's written down, then the alarm stops and the app opens. The alarm stops whatever
  /// becomes of the writing.
  public struct ImUp: LiveActivityIntent {
    public static let title: LocalizedStringResource = "I’m up"
    public static let openAppWhenRun = true

    private struct Listening {
      var write: (@Sendable (Date) async -> Void)?
      var missed: Date?
    }
    private static let listening = Mutex(Listening())

    /// The app gives what writes it down, first thing when it starts, before any page. A tap that came
    /// sooner is written then.
    public static func listen(_ write: @escaping @Sendable (Date) async -> Void) async {
      let missed = listening.withLock { now in
        now.write = write
        let missed = now.missed
        now.missed = nil
        return missed
      }
      if let missed { await write(missed) }
    }

    /// Comes back once it's written, or after 2 seconds: something that hangs must not keep it ringing.
    private static func writeDown(_ now: Date) async {
      let write = listening.withLock { heard in
        if heard.write == nil { heard.missed = now }
        return heard.write
      }
      guard let write else { return }
      let (done, ends) = AsyncStream.makeStream(of: Void.self)
      Task {
        await write(now)
        ends.finish()
      }
      Task {
        try? await Task.sleep(for: .seconds(2))
        ends.finish()
      }
      for await _ in done {}
    }

    @Parameter(title: "Alarm") var alarm: String

    public init() {}
    init(alarm: String) { self.alarm = alarm }

    public func perform() async throws -> some IntentResult {
      // First: stopping fails when the alarm is already gone, and they're up all the same.
      await Self.writeDown(Date())
      if let id = UUID(uuidString: alarm) { try? AlarmManager.shared.stop(id: id) }
      return .result()
    }
  }
#endif
