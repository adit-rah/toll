import Foundation
import TollCore
@preconcurrency import UserNotifications

/// A tap on one of Dusk's notifications. The heads-up only opens Dusk; Dawn's reminder (D123)
/// opens its start sheet. Listening starts at launch, so a tap that launched the app still lands.
@MainActor
public final class NotificationTaps: NSObject, UNUserNotificationCenterDelegate {
  public static let shared = NotificationTaps()

  /// Called on the main actor when Dawn's reminder was tapped.
  public var onDawn: (() -> Void)?

  override private init() {}

  public func listen() {
    UNUserNotificationCenter.current().delegate = self
  }

  public nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    guard response.notification.request.identifier.hasPrefix(DawnReminder.prefix) else { return }
    await MainActor.run { onDawn?() }
  }
}
