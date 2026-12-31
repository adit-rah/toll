#if canImport(SwiftUI)
  import CoreText
  import SwiftUI

  /// Measured from the font itself, and remembered: a page draws the same few words again and again.
  struct IdealWidth: ViewModifier {
    private let lines: [String]
    private let style: TypeStyle
    private let tabular: Bool
    @ScaledMetric private var size: CGFloat
    @Environment(\.legibilityWeight) private var legibility
    @Environment(\.multilineTextAlignment) private var side
    private static var known: [[AnyHashable]: Double] = [:]

    init(_ lines: [String], _ style: TypeStyle, tabular: Bool) {
      (self.lines, self.style, self.tabular) = (lines, style, tabular)
      _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.scalesWith.textStyle)
    }

    func body(content: Content) -> some View {
      // A hair less than the words take: SwiftUI asks again with the width they took, and there they
      // have to fit as well.
      content.frame(
        idealWidth: max(0, size * (lines.map(share).max() ?? 0) - 0.5),
        // Lines broken again as they're drawn can come out narrower, and they'd stand in from the edge.
        alignment: side == .center ? .center : side == .trailing ? .trailing : .leading)
    }

    /// Of the size, which the width grows with evenly.
    private func share(_ line: String) -> Double {
      let face = style.face(boldText: legibility == .bold)
      let key: [AnyHashable] = [line, style, face, tabular]
      if let share = Self.known[key] { return share }
      LookFonts.register()
      var font = CTFontCreateWithName(face as CFString, 100, nil)
      if tabular {
        let digits = CTFontDescriptorCreateCopyWithFeature(
          CTFontCopyFontDescriptor(font), kNumberSpacingType as CFNumber,
          kMonospacedNumbersSelector as CFNumber)
        font = CTFontCreateWithFontDescriptor(digits, 100, nil)
      }
      let set = NSAttributedString(
        string: line,
        attributes: [
          .init(kCTFontAttributeName as String): font,
          .init(kCTTrackingAttributeName as String): 100 * style.tracking,
        ])
      let width = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(set), nil, nil, nil)
      Self.known[key] = width / 100
      return width / 100
    }
  }
#endif
