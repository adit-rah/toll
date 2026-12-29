import Foundation
import LockDevice
@preconcurrency import ManagedSettings
@preconcurrency import ManagedSettingsUI
import Promises
import UIKit
import Words

/// What a locked app shows. It only reads: iPhone ignores what's written from here.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration {
    Self.locked(application.localizedDisplayName)
  }
  override func configuration(shielding application: Application, in category: ActivityCategory)
    -> ShieldConfiguration
  { Self.locked(application.localizedDisplayName) }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
    Self.locked(webDomain.domain)
  }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
    -> ShieldConfiguration
  { Self.locked(webDomain.domain) }

  private static func locked(_ name: String?) -> ShieldConfiguration {
    let now = Date()
    let isLarge = UITraitCollection.current.preferredContentSizeCategory.isAccessibilityCategory
    let screen = LockedAppScreen.of(
      LockHere.status(at: now), app: name, at: now, isLarge: isLarge
    ) { Format.time($0, in: .current) }
    return ShieldConfiguration(
      title: .init(text: screen.title, color: .label),
      subtitle: .init(text: screen.detail, color: .secondaryLabel),
      primaryButtonLabel: .init(text: screen.main.words, color: .label),
      secondaryButtonLabel: screen.second.map { .init(text: $0.words, color: .label) },
      secondaryButtonSubmenuItems: screen.menu.isEmpty ? nil : screen.menu.map(\.words))
  }
}
