#if canImport(SwiftUI)
  import CoreText
  import SwiftUI

  /// Measured from the font itself, and remembered: a page draws the same few words again and again.
  struct IdealWidth: ViewModifier {
    private let lines: [String]
    private let style: TypeStyle
    @ScaledMetric private var size: CGFloat
    @Environment(\.legibilityWeight) private var legibility
    private static var known: [[AnyHashable]: Double] = [:]

    init(_ lines: [String], _ style: TypeStyle, tabular: Bool) {
      // Digits as wide as each other are no wider than a nought.
      self.lines = tabular ? lines.map { $0.replacing(/\d/, with: "0") } : lines
      self.style = style
      _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.scalesWith.textStyle)
    }

    func body(content: Content) -> some View {
      // A hair too narrow, and the last word breaks.
      content.frame(idealWidth: (size * (lines.map(share).max() ?? 0)).rounded(.up))
    }

    /// Of the size, which the width grows with evenly.
    private func share(_ line: String) -> Double {
      let face = style.face(boldText: legibility == .bold)
      if let share = Self.known[[line, style, face]] { return share }
      LookFonts.register()
      let set = NSAttributedString(
        string: line,
        attributes: [
          .init(kCTFontAttributeName as String): CTFontCreateWithName(face as CFString, 100, nil),
          .init(kCTTrackingAttributeName as String): 100 * style.tracking,
        ])
      let width = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(set), nil, nil, nil)
      Self.known[[line, style, face]] = width / 100
      return width / 100
    }
  }
#endif
