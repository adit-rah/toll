#if os(iOS)
  import Foundation
  import os
  import TollCore
  @preconcurrency import UserNotifications

  /// Hands iOS the heads-up plan (D68, #104), Dawn's reminders beside it (D123) and the notice
  /// that nights off now use free nights (D146). Here rather
  /// than in TollData because the monitor replans at the week's turn (#127) and may import nothing
  /// larger; UserNotifications is a system framework, so the monitor stays small.
  public enum HeadsUpNotifications {
    /// How long an extension waits for iOS before it returns: its process can end soon after.
    static let patience = DispatchTimeInterval.seconds(2)

    /// Replaces everything pending with these. Dusk sends nothing else (D68, D123), so whatever
    /// was pending is an older plan. With `wait`, returns once iOS has every request, or after
    /// `patience`.
    public static func replace(
      _ headsUps: [HeadsUp], dawn: [DawnReminder] = [], notices: [LocalNotice] = [],
      calendar: Calendar = .current, wait: Bool = false
    ) {
      let center = UNUserNotificationCenter.current()
      center.removeAllPendingNotificationRequests()
      let added = DispatchGroup()
      let requests =
        headsUps.map {
          request(
            "headsUp-\(Int($0.at.timeIntervalSince1970))", title: $0.title, body: $0.body,
            at: $0.at, calendar: calendar)
        }
        + dawn.map {
          request($0.identifier, title: $0.title, body: $0.body, at: $0.at, calendar: calendar)
        }
        + notices.map {
          request($0.identifier, title: $0.title, body: $0.body, at: $0.at, calendar: calendar)
        }
      for request in requests {
        added.enter()
        center.add(request) { _ in added.leave() }
      }
      if wait { _ = added.wait(timeout: .now() + patience) }
    }

    /// No time zone in the trigger: like the night itself, it follows the phone's clock if the
    /// phone travels before the app next runs.
    static func request(
      _ identifier: String, title: String, body: String, at: Date, calendar: Calendar
    ) -> UNNotificationRequest {
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      let when = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at)
      return UNNotificationRequest(
        identifier: identifier, content: content,
        trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
    }

    /// From the monitor, which can't ask the person: only while iOS allows Dusk's notifications,
    /// so a plan never reaches iOS after the person turned them off there.
    public static func replaceIfAllowed(
      _ headsUps: [HeadsUp], dawn: [DawnReminder] = [], notices: [LocalNotice] = []
    ) {
      let allowed = OSAllocatedUnfairLock(initialState: false)
      let answered = DispatchSemaphore(value: 0)
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        let status = settings.authorizationStatus
        allowed.withLock { $0 = status != .notDetermined && status != .denied }
        answered.signal()
      }
      guard answered.wait(timeout: .now() + patience) == .success, allowed.withLock({ $0 })
      else { return }
      replace(headsUps, dawn: dawn, notices: notices, wait: true)
    }
  }
#endif
