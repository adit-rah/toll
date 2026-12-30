#if canImport(AlarmKit) && canImport(EventKit)
  import AlarmKit
  import EventKit
  import Foundation
  import Look
  import SwiftUI
  import TheDay

  /// iPhone's calendars, and its own alarm, which rings with the phone on silent.
  @MainActor public final class PhoneDay: DayPhone {
    private struct Nothing: AlarmMetadata {}

    /// Always the same one, so a second can't be left behind.
    private static let id = UUID(uuid: (0xDA, 0x7, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 1))
    private let calendar = PhoneCalendar()
    private let title: String

    /// `title` is what the alarm says as it rings.
    public init(title: String) {
      self.title = title
      // Nobody takes it off: there is one of these for as long as the app runs.
      _ = NotificationCenter.default.addObserver(
        forName: .EKEventStoreChanged, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.changed() }
      }
    }

    public var changed: () -> Void = {}
    public func busy(_ span: DateInterval) -> [DateInterval] { calendar.busy(span) }

    public func busyAhead(_ span: DateInterval) async -> [DateInterval] {
      await calendar.busyAhead(span)
    }
    public var allowed: Bool? { calendar.allowed }
    public func readAhead() async { await calendar.readAhead() }
    public func ask() async -> Bool { await calendar.ask() }
    public func calendars() -> [NamedCalendar] { calendar.calendars() }
    public func busy(in id: String, _ day: DateInterval) -> [DateInterval] {
      calendar.busy(in: id, day)
    }

    /// Without iPhone's yes it isn't set, and the page doesn't say that it rings.
    public func ring(at time: Date?) async {
      try? AlarmManager.shared.cancel(id: Self.id)
      guard let time, AlarmManager.shared.authorizationState == .authorized else { return }
      let attributes = AlarmAttributes<Nothing>(
        presentation: AlarmPresentation(
          alert: .init(title: LocalizedStringResource(stringLiteral: title))),
        tintColor: Colors.mainButton.color)
      _ = try? await AlarmManager.shared.schedule(
        id: Self.id,
        configuration: AlarmManager.AlarmConfiguration.alarm(
          schedule: .fixed(time), attributes: attributes))
    }
  }
#endif
