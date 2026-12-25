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
    Self.locked()
  }
  override func configuration(shielding application: Application, in category: ActivityCategory)
    -> ShieldConfiguration
  { Self.locked() }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
    Self.locked()
  }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
    -> ShieldConfiguration
  { Self.locked() }

  private static func locked() -> ShieldConfiguration {
    let words = SharedWords()
    // Without a time iPhone says it in its own words.
    let title = LockHere.unlockTime().map { words.appsLockedUntil($0).text }
    return ShieldConfiguration(
      title: title.map { .init(text: $0, color: .label) },
      primaryButtonLabel: .init(text: words.keepItLocked.text, color: .label),
      secondaryButtonLabel: .init(text: words.unlockMyApps.text, color: .label))
  }
}
