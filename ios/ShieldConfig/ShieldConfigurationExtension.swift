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
      backgroundColor: Night.ground,
      icon: padlock(),
      title: .init(text: screen.title, color: Night.words),
      subtitle: .init(text: screen.detail, color: Night.secondWords),
      primaryButtonLabel: .init(text: screen.main.words, color: Night.onButton),
      primaryButtonBackgroundColor: Night.button,
      secondaryButtonLabel: screen.second.map { .init(text: $0.words, color: Night.words) },
      secondaryButtonSubmenuItems: screen.menu.isEmpty ? nil : screen.menu.map(\.words))
  }

  /// A padlock on a quiet block.
  private static func padlock() -> UIImage? {
    let size = CGSize(width: 76, height: 76)
    let symbol = UIImage(
      systemName: "lock.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 34))?
      .withTintColor(Night.words, renderingMode: .alwaysOriginal)
    guard let symbol else { return nil }
    return UIGraphicsImageRenderer(size: size).image { _ in
      Night.block.setFill()
      UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 18).fill()
      symbol.draw(
        at: CGPoint(
          x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
    }
  }
}

/// The app's colors for the hours from the lock to the unlock, when nothing is white. They're written
/// again here because this program doesn't load the look: `Hour.locked` holds the same.
private enum Night {
  static let ground = color(0x060714)
  static let block = color(0xbecaf0, 0.10)
  static let words = color(0xdde3f5)
  static let secondWords = color(0xa9b0c8)
  static let button = color(0x8590b6)
  static let onButton = color(0x070a18)

  private static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
    UIColor(
      red: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
      blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
  }
}
