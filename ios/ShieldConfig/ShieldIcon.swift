import TollCore
import UIKit

/// Dusk's block screen colours and mark (the design canvas: amber on near-black, a moon), drawn in
/// code so the extension carries no asset. Always dark: the block screen is mostly seen at night.
/// The values are the dark `TollColor` tokens; the extension does not link TollUI.
enum ShieldIcon {
  static let background = rgb(0x131210)
  static let label = rgb(0xEEECE6)
  static let secondaryLabel = rgb(0xAAA69E)
  static let accent = rgb(0xE9B96E)
  static let onAccent = rgb(0x1C1408)

  /// The block's own symbol on a square amber tile, with the week's pauses as dots under the tile
  /// (#75, D67): the moon only for Sleep, so a Study block shows a book. The dots sat inside a
  /// tall tile, which read as a stretched icon with specks in it; under a square one they read as
  /// the count they are. One draw, in milliseconds.
  static func image(kind: Block.Kind, left: Int, max: Int) -> UIImage {
    let tile: CGFloat = 72
    let dot: CGFloat = 8
    let gap: CGFloat = 6
    let count = Swift.max(0, max)
    let size = CGSize(width: tile, height: count > 0 ? tile + 14 + dot : tile)
    return UIGraphicsImageRenderer(size: size).image { _ in
      accent.withAlphaComponent(0.14).setFill()
      UIBezierPath(
        roundedRect: CGRect(x: 0, y: 0, width: tile, height: tile), cornerRadius: 20
      ).fill()
      let config = UIImage.SymbolConfiguration(pointSize: 32, weight: .medium)
      if let symbol = UIImage(systemName: symbolName(kind), withConfiguration: config)?
        .withTintColor(accent, renderingMode: .alwaysOriginal)
      {
        let origin = CGPoint(
          x: (tile - symbol.size.width) / 2, y: (tile - symbol.size.height) / 2)
        symbol.draw(at: origin)
      }
      // The supply, as Home and the door draw it: filled for each left, outlined for each used.
      let width = CGFloat(count) * dot + CGFloat(Swift.max(0, count - 1)) * gap
      for index in 0..<count {
        let rect = CGRect(
          x: (tile - width) / 2 + CGFloat(index) * (dot + gap), y: tile + 14, width: dot,
          height: dot)
        let path = UIBezierPath(ovalIn: rect.insetBy(dx: 0.75, dy: 0.75))
        if index < left {
          accent.setFill()
          path.fill()
        } else {
          secondaryLabel.setStroke()
          path.lineWidth = 1.5
          path.stroke()
        }
      }
    }
  }

  /// Design §2.6's symbol for each kind of block (`TollSymbol.block`); the extension doesn't load
  /// TollUI.
  private static func symbolName(_ kind: Block.Kind) -> String {
    switch kind {
    case .sleep: "moon"
    case .study: "book"
    case .work: "briefcase"
    case .gym: "bolt"
    case .other: "ellipsis"
    }
  }

  private static func rgb(_ hex: UInt32) -> UIColor {
    UIColor(
      red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
