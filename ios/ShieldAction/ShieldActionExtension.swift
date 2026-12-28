import LockDevice
@preconcurrency import ManagedSettings

/// The two buttons on a locked app. Either one looks at the lock first, so an app that should have
/// unlocked by now does at the first tap.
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

  /// The second button is "Unlock my apps" or "I'm up", and only the app can ask what for. An app that
  /// should be unlocked has just the first one, and looking at the lock has unlocked it.
  private static func answer(_ action: ShieldAction, for one: (any Encodable)? = nil)
    -> ShieldActionResponse
  {
    let asksForMore = action == .secondaryButtonPressed
    LockHere.tap(asksForMore ? one : nil)
    return asksForMore ? .openParentalControlsApp : .close
  }
}
