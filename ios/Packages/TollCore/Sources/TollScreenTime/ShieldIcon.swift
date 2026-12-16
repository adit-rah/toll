#if os(iOS)
  import TollCore
  import UIKit

  /// Dusk's block screen colours and mark (the design canvas: amber on black, a moon), drawn in
  /// code so the extension carries no asset. Always the Night palette (D166), whatever the hour:
  /// the block screen is mostly seen at night, iOS keeps its own dark page under it (D127), and
  /// nothing we fill is brighter than 3% of white. The values are Night's `TollColor` tokens; the
  /// extension does not link TollUI. Here, not in the extension, so a demo can draw the same
  /// picture (`shield`).
  public enum ShieldIcon {
    public static let background = rgb(0x000000)
    public static let label = rgb(0xE8CCA5)
    public static let secondaryLabel = rgb(0xCCB290)
    static let accent = rgb(0xEBA14B)
    /// "Never mind" on Night's main button, the dark amber panel (`accentFill`, D166): a bright
    /// amber capsule would be the brightest fill on a screen seen in the dark. iOS 26 draws its
    /// label white whatever colour it's given (D127), 13.8:1 here; Night's button words, 8.1:1,
    /// if iOS ever honours them.
    public static let button = rgb(0x3A2A16)
    public static let onButton = rgb(0xEEBF7C)
    /// "Use a pause" on iOS 26's own grey capsule (about #40403F): Night's first text, 6.7:1.
    public static let buttonSecondaryLabel = rgb(0xE8CCA5)
    /// The picture's tile: Night's amber panel, opaque, so it stays under 3% of white on iOS's page
    /// (the amber at 14% over that page was 3.6%).
    static let tile = rgb(0x3A2A16)

    /// The block's own symbol on a dark amber tile, with the week's pauses as dots under it (#75, D67):
    /// the moon only for Sleep, so a Study block shows a book. One draw, in milliseconds.
    public static func image(kind: Block.Kind, left: Int, max: Int) -> UIImage {
      let size = CGSize(width: 72, height: 88)
      return UIGraphicsImageRenderer(size: size).image { _ in
        tile.setFill()
        UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 20).fill()
        let config = UIImage.SymbolConfiguration(pointSize: 30, weight: .medium)
        if let symbol = UIImage(systemName: symbolName(kind), withConfiguration: config)?
          .withTintColor(accent, renderingMode: .alwaysOriginal)
        {
          let origin = CGPoint(
            x: (size.width - symbol.size.width) / 2, y: 36 - symbol.size.height / 2)
          symbol.draw(at: origin)
        }
        // The supply, as Home and the door draw it: filled for each left, outlined for each used.
        let dot: CGFloat = 9
        let gap: CGFloat = 5
        let count = Swift.max(0, max)
        let width = CGFloat(count) * dot + CGFloat(Swift.max(0, count - 1)) * gap
        for index in 0..<count {
          let rect = CGRect(
            x: (size.width - width) / 2 + CGFloat(index) * (dot + gap), y: 66, width: dot,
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
#endif
