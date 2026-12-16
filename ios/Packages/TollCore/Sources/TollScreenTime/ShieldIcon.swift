#if os(iOS)
  import TollCore
  import UIKit

  /// Dusk's block screen colours and mark (the design canvas: amber on black, a moon), drawn in
  /// code so the extension carries no asset. Always the Night palette (`Palette.blockScreen`,
  /// D166): the block screen is mostly seen at night, and iOS keeps its own dark page under it
  /// (D127). The values are Night's `TollColor` tokens, but for the buttons, which follow what
  /// iOS 26 draws; the extension does not link TollUI. Here, not in the extension, so a demo can
  /// draw the same picture (`shield`).
  public enum ShieldIcon {
    public static let background = rgb(0x000000)
    public static let label = rgb(0xE8CCA5)
    public static let secondaryLabel = rgb(0xCCB290)
    static let accent = rgb(0xEBA14B)
    /// "Never mind" (D127). iOS 26 draws its label white whatever colour it's given, and white on
    /// `accent` is 1.8:1; on this deeper amber it's 5.7:1, and this light label 5.2:1 if iOS honours
    /// it. No amber holds 4.5:1 with both white and the dark `onAccent` (#1C1408): white wins.
    public static let button = rgb(0x8A5D1E)
    public static let onButton = rgb(0xF6F4EF)
    /// "Use a pause" on iOS 26's own grey capsule (about #40403F), where `secondaryLabel` is 4.3:1:
    /// the increased-contrast secondary label, 5.6:1.
    public static let buttonSecondaryLabel = rgb(0xC2BEB6)

    /// The block's own symbol on a soft amber tile, with the week's pauses as dots under it (#75, D67):
    /// the moon only for Sleep, so a Study block shows a book. One draw, in milliseconds.
    public static func image(kind: Block.Kind, left: Int, max: Int) -> UIImage {
      let size = CGSize(width: 72, height: 88)
      return UIGraphicsImageRenderer(size: size).image { _ in
        accent.withAlphaComponent(0.14).setFill()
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
