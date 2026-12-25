import LockDevice
@preconcurrency import ManagedSettings

/// The two buttons on a locked app. Either one looks at the lock first, so an app that should have
/// unlocked by now does at the first tap.
final class ShieldActionExtension: ShieldActionDelegate {
  override func handle(
    action: ShieldAction, for application: ApplicationToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action)) }

  override func handle(
    action: ShieldAction, for webDomain: WebDomainToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action)) }

  override func handle(
    action: ShieldAction, for category: ActivityCategoryToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) { completionHandler(Self.answer(action)) }

  /// The second button is "Unlock my apps", and only the app can ask what for.
  private static func answer(_ action: ShieldAction) -> ShieldActionResponse {
    LockHere.look(.tap)
    return action == .secondaryButtonPressed ? .openParentalControlsApp : .close
  }
}
