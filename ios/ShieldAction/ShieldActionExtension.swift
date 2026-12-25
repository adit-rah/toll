import Foundation
@preconcurrency import ManagedSettings
import TollCore
import TollScreenTime

/// The block screen's buttons (D32, after Opal): "Never mind" closes; "Use a pause" opens the app at
/// the pause sheet (D67). Either reconciles first, so a block still up after it should have ended
/// comes down at the first tap (B-4, B-5). "Never mind" taps are what "times it stopped you" counts
/// (D24); "Use a pause" is logged apart, as asking for a pause (#44). A pause lifts only its own
/// block (D136), so the ask names the block the screen showed, found as ShieldConfig finds it, and
/// for an app more than one block locks it asks for none (D142).
final class ShieldActionExtension: ShieldActionDelegate {
  override func handle(
    action: ShieldAction, for application: ApplicationToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) {
    if PhoneTestTap.took(application) { return completionHandler(.close) }
    completionHandler(Self.respond(to: action, app: application, category: nil, site: nil))
  }

  override func handle(
    action: ShieldAction, for webDomain: WebDomainToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) {
    completionHandler(Self.respond(to: action, app: nil, category: nil, site: webDomain))
  }

  override func handle(
    action: ShieldAction, for category: ActivityCategoryToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) {
    if PhoneTestTap.took(category) { return completionHandler(.close) }
    completionHandler(Self.respond(to: action, app: nil, category: category, site: nil))
  }

  private static func respond(
    to action: ShieldAction, app: ApplicationToken?, category: ActivityCategoryToken?,
    site: WebDomainToken?
  ) -> ShieldActionResponse {
    // A shield still up after the lock was ended comes down, and nothing is asked of the old state.
    if OldShields.liftIfEnded() { return .close }
    guard action == .secondaryButtonPressed else {
      Coordinator.live().wake(.blockScreen)
      return .close
    }
    switch ask(app: app, category: category, site: site) {
    case .block(let block):
      Coordinator.live().wake(.doorAsked, [.askDoor(Date(), block: block)])
      return .openParentalControlsApp
    case .lockedByMore:
      // A screen drawn before a second block started still had the button (D142). Nothing is
      // asked, so no pause is spent on an app another block keeps locked; iOS draws the screen
      // again, now naming both blocks without the button.
      Coordinator.live().wake(.doorRefused)
      return .defer
    }
  }

  /// The block the screen showed, or none when more than one surely locks the app (D142); nil
  /// when the state can't be read or the block can't be told, and the sheet picks. Decided on the
  /// state as reconciled now, so a block that has started before its wake ran counts, with one
  /// wake and one log line after: the ask's, or the refusal's.
  private static func ask(
    app: ApplicationToken?, category: ActivityCategoryToken?, site: WebDomainToken?
  ) -> PauseAsk {
    let clock = SystemClock()
    let state = DuskStore().loadIfReadable()?.reconciled(clock: clock)
    let naming =
      state.map {
        Blocklist.blocks($0.activeBlocks, containing: app, category: category, site: site)
          .map(\.id)
      } ?? []
    return PauseAsk(
      state: state, naming: naming, categoryOnly: app == nil && site == nil && category != nil,
      now: state?.lockTime(clock: clock) ?? clock.now)
  }
}
