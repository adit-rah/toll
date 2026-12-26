#if os(iOS)
  import AlarmKit
  import Foundation
  import Promises
  import Start
  import UIKit
  @preconcurrency import UserNotifications
  import WidgetKit

  /// iPhone, asked the few things this version can ask it.
  public struct PhoneAsking: AskingPhone {
    public init() {}

    public func already(_ question: SystemQuestion) async -> Bool? {
      guard question == .notifications else { return nil }
      switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
      case .notDetermined: return nil
      case .denied: return false
      case .authorized, .provisional, .ephemeral: return true
      @unknown default: return nil
      }
    }

    public func ask(_ question: SystemQuestion) async -> Bool? {
      switch question {
      case .notifications:
        return
          (try? await UNUserNotificationCenter.current()
          .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
      case .alarms:
        return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
      case .systemSettings:
        if let link = URL(string: UIApplication.openSettingsURLString) { _ = await open(link) }
        return nil
      case .widgetGallery: return await hasAWidget() ? true : nil
      case .health, .screenTime, .calendar, .location, .microphone, .reminders, .speech,
        .chooseApps, .chooseAlwaysOpen, .chooseContact, .pay:
        return nil
      }
    }

    /// iPhone has no way to add one for them, so the answer is whether one of ours is there.
    private func hasAWidget() async -> Bool {
      await withCheckedContinuation { waiting in
        WidgetCenter.shared.getCurrentConfigurations { found in
          waiting.resume(returning: (try? found.get())?.isEmpty == false)
        }
      }
    }

    public func call(_ number: String) async -> Bool { await dial("tel", number) }
    public func text(_ number: String) async -> Bool { await dial("sms", number) }

    private func dial(_ scheme: String, _ number: String) async -> Bool {
      // As given: a number with something taken out of it is someone else's.
      guard let link = URL(string: "\(scheme):\(number)") else { return false }
      return await open(link)
    }

    @MainActor public func open(_ link: URL) async -> Bool {
      await withCheckedContinuation { waiting in
        UIApplication.shared.open(link, options: [:]) { waiting.resume(returning: $0) }
      }
    }

    /// iPhone's own share sheet. What's on it goes where the person sends it, and nowhere else.
    @MainActor public func share(_ shared: Shared) async {
      // Windows and files come with the parts that make them.
      let item: Any? = if case .invitation(let link) = shared { link } else { shared.words }
      guard let item else { return }
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      var top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
      while let shown = top?.presentedViewController { top = shown }
      guard let top else { return }
      let sheet = UIActivityViewController(
        activityItems: [item], applicationActivities: nil)
      sheet.popoverPresentationController?.sourceView = top.view
      top.present(sheet, animated: true)
    }
  }
#endif
