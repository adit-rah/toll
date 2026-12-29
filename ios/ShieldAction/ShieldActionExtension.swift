import LockDevice
@preconcurrency import ManagedSettings

/// The buttons on a locked app, and the menu of the second. Each one looks at the lock first, so an app
/// that should have unlocked by now does at the first tap.
final class ShieldActionExtension: ShieldActionDelegate {
  override func handle(
    action: ShieldAction, for application: ApplicationToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action, for: application)) }

  override func handle(
    action: ShieldAction, for webDomain: WebDomainToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action, for: webDomain)) }

  override func handle(
    action: ShieldAction, for category: ActivityCategoryToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action)) }

  /// iPhone says only which of the menu's lines it was, so `LockedAppScreen` keeps their places: first
  /// "It's urgent", then "I need 5 minutes" where any are left. With none left that line is "I can't
  /// sleep", and the lock refuses the 5 minutes. All but the first go on in the app, which shows the wait
  /// and what can help. An app that should be unlocked has just the main button.
  private static func answer(_ action: ShieldAction, for one: (any Encodable)? = nil)
    -> ShieldActionResponse
  {
    switch action {
    case .primaryButtonPressed:
      LockHere.tap(nil)
      return .close
    case .firstSecondarySubmenuItemPressed:
      // Nothing is left to do here once they're open. If the lock couldn't, the app has other ways out.
      switch LockHere.tap(one, .unlock(.urgent)) {
      case .done, .refused(.notLocked, _): return .none
      default: return .openParentalControlsApp
      }
    case .secondSecondarySubmenuItemPressed: LockHere.tap(one, .unlock(.fiveMinutes))
    default: LockHere.tap(one)
    }
    return .openParentalControlsApp
  }
}
