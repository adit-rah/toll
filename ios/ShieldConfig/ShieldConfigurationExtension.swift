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
    // The time the blocks run by: a clock set forward doesn't end one here (D12, D142).
    let now = state?.lockTime(clock: SystemClock()) ?? Date()
    // The blocks on that name the app: the one locking it is shown, and with more than one
    // locking it the screen names them all and offers no pause (D136, D142).
    let naming =
      state.map {
        Blocklist.blocks($0.activeBlocks, containing: app, category: category, site: site)
          .map(\.id)
      } ?? []
    let text = ShieldText(state: state, naming: naming, now: now, site: isSite)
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
}
