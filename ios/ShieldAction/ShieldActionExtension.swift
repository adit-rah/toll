import LockDevice
@preconcurrency import ManagedSettings
import Promises
import WidgetKit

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

  /// "I'm up" has no menu and goes on in the app, as do all lines of the menu but "It's urgent". An app
  /// that should be unlocked has just the main button.
  private static func answer(_ action: ShieldAction, for one: (any Encodable)? = nil)
    -> ShieldActionResponse
  {
    let line: LockedMenuLine
    switch action {
    case .primaryButtonPressed:
      LockHere.tap(nil)
      return .close
    case .firstSecondarySubmenuItemPressed: line = .first
    case .secondSecondarySubmenuItemPressed: line = .second
    case .thirdSecondarySubmenuItemPressed: line = .third
    default:
      LockHere.tap(one)
      return .openParentalControlsApp
    }
    let answer = LockHere.tap(line, in: one)
    if line.command != nil { WidgetCenter.shared.reloadAllTimelines() }
    guard line == .first else { return .openParentalControlsApp }
    switch answer {
    // Nothing is left to do here once they're open. If nothing will lock them again, the app says so.
    case .done(let status) where !status.hasNoTimerToLock: return .none
    case .refused(.notLocked, _): return .none
    default: return .openParentalControlsApp
    }
  }
}
