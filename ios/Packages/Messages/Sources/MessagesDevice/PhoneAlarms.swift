#if canImport(AlarmKit)
  import AlarmKit
  import Foundation
  import Messages
  import SwiftUI

  /// iPhone's own alarm, which rings with the phone on silent and has iPhone's Stop button.
  public struct PhoneAlarms: AlarmClock {
    private struct Nothing: AlarmMetadata {}

    private let title: LocalizedStringResource
    private let tint: Color

    /// The app hands in the words and the color.
    public init(title: LocalizedStringResource, tint: Color) {
      self.title = title
      self.tint = tint
    }

    public func waiting() async -> [UUID] {
      let alarms = (try? AlarmManager.shared.alarms) ?? []
      return alarms.filter { $0.state == .scheduled }.map(\.id)
    }

    public func schedule(_ alarm: WakeAlarm) async -> Bool {
      let attributes = AlarmAttributes<Nothing>(
        presentation: AlarmPresentation(alert: .init(title: title)), tintColor: tint)
      let configuration = AlarmManager.AlarmConfiguration.alarm(
        schedule: .fixed(alarm.at), attributes: attributes)
      return (try? await AlarmManager.shared.schedule(id: alarm.id, configuration: configuration))
        != nil
    }

    public func cancel(_ id: UUID) async {
      try? AlarmManager.shared.cancel(id: id)
    }
  }
#endif
