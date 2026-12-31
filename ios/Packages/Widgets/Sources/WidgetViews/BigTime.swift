#if canImport(SwiftUI)
  import Look
  import SwiftUI

  /// A time or a length on one line, with what it counts at half its size, as on Tonight.
  struct BigTime: View {
    private let words: String
    private let style: TypeStyle
    @ScaledMetric private var size: CGFloat
    @Environment(\.legibilityWeight) private var legibility

    init(_ words: String, _ style: TypeStyle) {
      (self.words, self.style) = (words, style)
      _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.scalesWith.textStyle)
    }

    var body: some View {
      Text(drawn)
        .typeStyle(style)
        .lineLimit(1)
        // Only width may shrink it. Left to the height too, iOS 26 draws it at a fraction.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, -size * BigNumber.toTheLeft(words, tabular: false))
    }

    private var drawn: AttributedString {
      BigNumber.pieces(words).reduce(into: AttributedString()) { whole, piece in
        if piece.before > 0 {
          // A space of just that width: our font's is a quarter of its size.
          var space = AttributedString("\u{a0}")
          space.font = font(size * piece.before * 4)
          space.tracking = 0
          whole += space
        }
        var part = AttributedString(piece.text)
        part.font = font(size * (piece.isUnit ? TypeStyle.unit.size : 1))
        // Small letters set as close as large numbers would run together.
        part.tracking = piece.isUnit ? 0 : size * style.tracking
        whole += part
      }
    }

    private func font(_ size: Double) -> Font {
      LookFonts.register()
        ? .custom(style.face(boldText: legibility == .bold), fixedSize: size)
        : .system(size: size, weight: .medium)
    }
  }
#endif
