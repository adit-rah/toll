#if os(iOS)
  import Foundation
  import PhoneTestSharedDevice
  @preconcurrency import UserNotifications

  enum Notes {
    static func sendQuietly() async -> String {
      let center = UNUserNotificationCenter.current()
      guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else {
        return "Notifications aren't allowed. Turn them on in Settings."
      }
      let content = UNMutableNotificationContent()
      content.title = "Test note"
      content.body = "This one should not light the screen."
      content.interruptionLevel = .passive
      let request = UNNotificationRequest(
        identifier: "phonetest", content: content,
        trigger: UNTimeIntervalNotificationTrigger(timeInterval: 30, repeats: false))
      center.removeDeliveredNotifications(withIdentifiers: ["phonetest"])
      do {
        try await center.add(request)
      } catch {
        return "iPhone refused: \(error.localizedDescription)"
      }
      Journal.add("note.sent")
      return "Lock the phone now. It arrives in 30 seconds."
    }

    static func answer(lit: Bool) async {
      let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
        .contains { $0.request.identifier == "phonetest" }
      // Without proof it came, a dark screen says nothing.
      guard delivered || lit else { return }
      Journal.add("note.answer", ["lit": lit ? "1" : "0"])
    }
  }
#endif
