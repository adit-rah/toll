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
    make(app: nil, category: nil, site: true)
  }

  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
    -> ShieldConfiguration
  {
    make(app: nil, category: category.token, site: true)
  }

  private func make(
    app: ApplicationToken?, category: ActivityCategoryToken?, site: Bool = false
  ) -> ShieldConfiguration {
    let state = DuskStore().loadIfReadable()
    if state == nil { logger.error("state unreadable") }
    let text = ShieldText(
      state: state, block: state.flatMap { block(in: $0, app: app, category: category) },
      now: Date(), site: site)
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

  /// The active block that names this app; the Sleep block when several do or none can be told apart.
  private func block(in state: DuskState, app: ApplicationToken?, category: ActivityCategoryToken?)
    -> Block?
  {
    let active = state.activeBlocks
    let naming = Blocklist.blocks(active, containing: app, category: category)
    return naming.first(where: \.isSleep) ?? naming.first ?? active.first(where: \.isSleep)
      ?? active.first
  }
}
