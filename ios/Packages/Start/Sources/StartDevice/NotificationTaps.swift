#if os(iOS)
  import Messages
  import MessagesDevice
  import Promises
  @preconcurrency import UserNotifications

  /// Hears the taps on the app's notifications. One shown while the app is in front stays quiet, as
  /// iPhone does by itself: the page says the same.
  public final class NotificationTaps: NSObject, UNUserNotificationCenterDelegate {
    private let tapped: @MainActor @Sendable (AppCommand) async -> Void

    private init(_ tapped: @escaping @MainActor @Sendable (AppCommand) async -> Void) {
      self.tapped = tapped
    }

    /// Before the app finishes launching, or the tap that launched it is lost. Hold on to what comes
    /// back: iPhone doesn't.
    public static func listen(
      _ tapped: @escaping @MainActor @Sendable (AppCommand) async -> Void
    ) -> NotificationTaps {
      let taps = NotificationTaps(tapped)
      UNUserNotificationCenter.current().delegate = taps
      return taps
    }

    public func userNotificationCenter(
      _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
      let action = response.actionIdentifier
      guard action != UNNotificationDismissActionIdentifier else { return }
      let info = response.notification.request.content.userInfo
      let command = NotificationTap.command(
        button: action == UNNotificationDefaultActionIdentifier ? nil : Int(action),
        opens: info[PhoneNotifications.opensKey] as? String,
        commands: info[PhoneNotifications.commandsKey] as? [Data] ?? [])
      if let command { await tapped(command) }
    }
  }
#endif
