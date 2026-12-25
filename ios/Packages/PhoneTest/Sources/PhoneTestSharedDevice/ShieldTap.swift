#if os(iOS)
  import Foundation
  @preconcurrency import ManagedSettings
  import PhoneTest
  import WidgetKit

  /// The shield action extension's whole class:
  /// `final class ShieldAction: PhoneTestShieldAction {}`.
  open class PhoneTestShieldAction: ShieldActionDelegate {
    override open func handle(
      action: ShieldAction, for application: ApplicationToken,
      completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
      Self.record("app", Self.label(application))
      completionHandler(.close)
    }

    override open func handle(
      action: ShieldAction, for category: ActivityCategoryToken,
      completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
      Self.record("group", "-")
      completionHandler(.close)
    }

    /// A letter for each different ticket, in the order they came. The ticket itself stays on the
    /// phone.
    private static func label(_ token: ApplicationToken) -> String {
      guard let data = try? JSONEncoder().encode(token) else { return "?" }
      var known = Journal.kept([Data].self, as: "tokens") ?? []
      if !known.contains(data) {
        known.append(data)
        Journal.keep(known, as: "tokens")
      }
      let index = known.firstIndex(of: data) ?? 0
      return index < 26 ? String(UnicodeScalar(UInt8(65 + index))) : "\(index)"
    }

    private static func record(_ handed: String, _ label: String) {
      Journal.add(
        "app.tap",
        ["handed": handed, "label": label, "build": Phone.install, "boot": "\(Phone.boot)"])
      guard TestLock.isLocked else { return }
      Journal.keep(Date(), as: "refresh")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
#endif
