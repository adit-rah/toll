#if canImport(UserNotifications)
  import Foundation
  import Messages
  import Promises
  import UserNotifications

  /// iPhone's notification list. Which ones are sent, when and how loudly is decided before this.
  public struct PhoneNotifications: NotificationCentre {
    /// What a tap or a held button carries back: the message and, for a button, its command.
    public static let messageKey = "message"
    public static let commandsKey = "commands"
    public static let opensKey = "opens"

    public init() {}

    private var centre: UNUserNotificationCenter { .current() }

    public func isAllowed() async -> Bool {
      let status = await centre.notificationSettings().authorizationStatus
      return status == .authorized || status == .provisional
    }

    public func add(_ planned: Planned) async -> Bool {
      let message = planned.message.message
      let content = UNMutableNotificationContent()
      content.title = message.title.text
      content.body = message.detail?.text ?? ""
      content.sound = planned.sound ? .default : nil
      content.interruptionLevel = planned.passive ? .passive : .active
      var info: [String: Any] = [
        Self.messageKey: message.id, Self.opensKey: message.opens.rawValue,
      ]
      let buttons = message.buttons + (planned.fewer.map { [$0] } ?? [])
      let commands = buttons.compactMap { try? JSONEncoder().encode($0.command) }
      if !commands.isEmpty {
        info[Self.commandsKey] = commands
        content.categoryIdentifier = await category(for: message.id, buttons)
      }
      content.userInfo = info

      let wait = planned.at.timeIntervalSinceNow
      let trigger =
        wait > 1 ? UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false) : nil
      let request = UNNotificationRequest(
        identifier: planned.identifier, content: content, trigger: trigger)
      return (try? await centre.add(request)) != nil
    }

    public func pending() async -> [String] {
      await centre.pendingNotificationRequests().map(\.identifier)
    }

    public func remove(_ identifiers: [String]) async {
      centre.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func delivered() async -> [String] {
      await centre.deliveredNotifications().map(\.request.identifier)
    }

    public func removeDelivered(_ identifiers: [String]) async {
      centre.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    /// The buttons shown when a notification is held. Others' categories are kept.
    private func category(for message: Message.ID, _ buttons: [Message.Button]) async -> String {
      let id = Planned.prefix + message
      let actions = buttons.enumerated().map { index, button in
        // A page can only be shown with the app in front.
        UNNotificationAction(
          identifier: "\(index)", title: button.label.text,
          options: button.command.opensAPage ? [.foreground] : [])
      }
      var all = await centre.notificationCategories().filter { $0.identifier != id }
      all.insert(
        UNNotificationCategory(identifier: id, actions: actions, intentIdentifiers: []))
      centre.setNotificationCategories(all)
      return id
    }
  }
#endif
