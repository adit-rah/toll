#if os(iOS)
  import AlarmKit
  import Foundation
  import Promises
  import Start
  import UIKit
  @preconcurrency import UserNotifications

  /// iPhone, asked the few things this version can ask it.
  public struct PhoneAsking: AskingPhone {
    public init() {}

    public func ask(_ question: SystemQuestion) async -> Bool? {
      switch question {
      case .notifications:
        return
          (try? await UNUserNotificationCenter.current()
          .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
      case .alarms:
        return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
      case .systemSettings:
        if let link = URL(string: UIApplication.openSettingsURLString) { await open(link) }
        return nil
      case .health, .screenTime, .calendar, .location, .microphone, .reminders, .speech,
        .chooseApps, .chooseAlwaysOpen, .chooseContact, .pay, .widgetGallery:
        return nil
      }
    }

    public func call(_ number: String) async { await dial("tel", number) }
    public func text(_ number: String) async { await dial("sms", number) }

    private func dial(_ scheme: String, _ number: String) async {
      // As given: a number with something taken out of it is someone else's.
      if let link = URL(string: "\(scheme):\(number)") { await open(link) }
    }

    /// On the main actor and without waiting: the waiting one hands its options across actors.
    @MainActor public func open(_ link: URL) {
      UIApplication.shared.open(link)
    }

    public func share(_ shared: Shared) async {}
  }
#endif
