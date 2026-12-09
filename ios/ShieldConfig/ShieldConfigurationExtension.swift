@preconcurrency import ManagedSettings
@preconcurrency import ManagedSettingsUI
import OSLog
import TollCore
import TollScreenTime
import UIKit

/// The block screen (spec §7, D32). Reads the shared state and never writes: writes from here are
/// ignored on device and are a review risk. Must return in milliseconds.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  /// Read in Console with the phone attached: whether this process could read the state (#218).
  private let logger = Logger(subsystem: "com.advan.toll", category: "shield")

  override func configuration(shielding application: Application) -> ShieldConfiguration {
    make(app: application.token, category: nil)
  }

  override func configuration(shielding application: Application, in category: ActivityCategory)
    -> ShieldConfiguration
  {
    make(app: application.token, category: category.token)
  }

  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
    make(app: nil, category: nil, site: webDomain.token, isSite: true)
  }

  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
    -> ShieldConfiguration
  {
    make(app: nil, category: category.token, site: webDomain.token, isSite: true)
  }

  private func make(
    app: ApplicationToken?, category: ActivityCategoryToken?, site: WebDomainToken? = nil,
    isSite: Bool = false
  ) -> ShieldConfiguration {
    let state = DuskStore().loadIfReadable()
    if state == nil { logger.error("state unreadable") }
    let text = ShieldText(
      state: state,
      block: state.flatMap { block(in: $0, app: app, category: category, site: site) },
      now: Date(), site: isSite)
    return ShieldConfiguration(
      backgroundBlurStyle: nil,
      backgroundColor: ShieldIcon.background,
      icon: ShieldIcon.image(kind: text.kind, left: text.unlocksLeft, max: text.unlocksMax),
      title: .init(text: text.title, color: ShieldIcon.label),
      subtitle: .init(text: text.subtitle, color: ShieldIcon.secondaryLabel),
      primaryButtonLabel: .init(text: Copy.Shield.neverMind, color: ShieldIcon.onButton),
      primaryButtonBackgroundColor: ShieldIcon.button,
      secondaryButtonLabel: text.offersDoor
        ? .init(text: Copy.Shield.unlock, color: ShieldIcon.buttonSecondaryLabel) : nil)
  }

  /// The active block that names this app and isn't paused, its shield being the one up (D136):
  /// the Sleep block when several do, and when none can be told apart.
  private func block(
    in state: DuskState, app: ApplicationToken?, category: ActivityCategoryToken?,
    site: WebDomainToken?
  ) -> Block? {
    let naming = Blocklist.blocks(
      state.activeBlocks, containing: app, category: category, site: site)
    return state.shownBlock(naming: naming.map(\.id))
  }
}
