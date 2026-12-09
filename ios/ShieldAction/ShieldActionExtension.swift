import Foundation
@preconcurrency import ManagedSettings
import TollCore
import TollScreenTime

/// The block screen's buttons (D32, after Opal): "Never mind" closes; "Use a pause" opens the app at
/// the pause sheet (D67). Either reconciles first, so a block still up after it should have ended
/// comes down at the first tap (B-4, B-5). "Never mind" taps are what "times it stopped you" counts
/// (D24); "Use a pause" is logged apart, as asking for a pause (#44). A pause lifts only its own
/// block (D136), so the ask names the block the screen showed, found as ShieldConfig finds it.
final class ShieldActionExtension: ShieldActionDelegate {
  override func handle(
    action: ShieldAction, for application: ApplicationToken,
    completionHandler: @escaping (ShieldActionResponse) -> Void
  ) {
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
    completionHandler(Self.respond(to: action, app: nil, category: category, site: nil))
  }

  private static func respond(
    to action: ShieldAction, app: ApplicationToken?, category: ActivityCategoryToken?,
    site: WebDomainToken?
  ) -> ShieldActionResponse {
    let unlocks = action == .secondaryButtonPressed
    if unlocks {
      let block = shown(app: app, category: category, site: site)
      Coordinator.live().wake(.doorAsked, [.askDoor(Date(), block: block)])
    } else {
      Coordinator.live().wake(.blockScreen)
    }
    return unlocks ? .openParentalControlsApp : .close
  }

  /// The block the screen showed; nil when the state can't be read, and the sheet picks.
  private static func shown(
    app: ApplicationToken?, category: ActivityCategoryToken?, site: WebDomainToken?
  ) -> BlockID? {
    guard let state = DuskStore().loadIfReadable() else { return nil }
    let naming = Blocklist.blocks(
      state.activeBlocks, containing: app, category: category, site: site)
    return state.shownBlock(naming: naming.map(\.id))?.id
  }
}
