#if canImport(SwiftUI)
  import CoreText
  import SwiftUI

  #if canImport(UIKit)
    import UIKit
  #endif

  extension RGB {
    public var color: Color {
      Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
  }

  public enum LookFonts {
    /// False leaves the words in iPhone's own font, at the same sizes and weights.
    private static let registered: Bool = {
      guard let url = FontFile.url else { return false }
      let added = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      #if canImport(UIKit)
        // Registering twice fails, so ask for the font itself.
        return UIFont(name: TypeStyle.Weight.regular.faceName, size: 17) != nil
      #else
        return added
      #endif
    }()

    /// Call at launch. Safe to call again.
    @discardableResult
    public static func register() -> Bool { registered }
  }

  extension TypeStyle.ScalesWith {
    public var textStyle: Font.TextStyle {
      switch self {
      case .largeTitle: .largeTitle
      case .title: .title
      case .title2: .title2
      case .title3: .title3
      case .body: .body
      case .subheadline: .subheadline
      }
    }
  }

  extension TypeStyle.Weight {
    var system: Font.Weight {
      switch self {
      case .regular: .regular
      case .medium: .medium
      case .semibold: .semibold
      case .bold: .bold
      }
    }
  }

  private struct TypeStyled: ViewModifier {
    @ScaledMetric private var size: CGFloat
    @ScaledMetric private var line: CGFloat
    @Environment(\.legibilityWeight) private var legibility
    private let style: TypeStyle
    private let tabular: Bool

    init(_ style: TypeStyle, tabular: Bool) {
      self.style = style
      self.tabular = tabular
      let textStyle = style.scalesWith.textStyle
      _size = ScaledMetric(wrappedValue: style.size, relativeTo: textStyle)
      _line = ScaledMetric(wrappedValue: style.lineHeight, relativeTo: textStyle)
    }

    private var font: Font {
      // iPhone's own font answers Bold Text by itself, so only our faces are stepped up.
      let font: Font =
        LookFonts.register()
        ? .custom(style.face(boldText: legibility == .bold), fixedSize: size)
        : .system(size: size, weight: style.weight.system)
      return tabular ? font.monospacedDigit() : font
    }

    @ViewBuilder func body(content: Content) -> some View {
      let styled = content.font(font).tracking(size * style.tracking)
      // Ours alone: a Mac draws these words only in tests, and there as the phone does.
      if #available(macOS 26, *) {
        // `lineSpacing` can't go below the font's own line, which is taller than 66/66 and 34/40.
        styled.lineHeight(.exact(points: line))
          // A line set tighter than the font's own is drawn low by the difference, so it's lifted.
          .textRenderer(
            Overhang(
              room: size * FontFile.overhang,
              lift: max(0, size * FontFile.naturalLine - line)))
      } else {
        styled
      }
    }
  }

  /// A line as tight as its letters would cut off the ones that hang below it, such as a g, or
  /// reach above it, such as an Å. This lets them be drawn there, and layout doesn't change. Never any
  /// room at the sides: iPhone breaks the lines again in that width as it draws, and they run out of
  /// their place.
  private struct Overhang: TextRenderer {
    let room: CGFloat
    let lift: CGFloat

    var displayPadding: EdgeInsets {
      EdgeInsets(top: room, leading: 0, bottom: room, trailing: 0)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
      context.translateBy(x: 0, y: -lift)
      for line in layout { context.draw(line) }
    }
  }

  extension View {
    /// Sets the type, and grows it with the person's text size. `tabular` lines numbers up in lists.
    ///
    /// Every line, the first and last too, is exactly the style's line height, so words take whole
    /// multiples of it and gaps are measured from their box. Whoever draws pages adds no
    /// `lineSpacing` or padding for leading, and leaves height free: never a fixed frame around words.
    public func typeStyle(_ style: TypeStyle, tabular: Bool = false) -> some View {
      modifier(TypeStyled(style, tabular: tabular))
    }

    /// Asked for no width, it wants that of the widest of these set in this type. How wide it's drawn
    /// doesn't change. `ViewThatFits` decides by it.
    public func ideallyAsWide(
      as lines: [String], _ style: TypeStyle, tabular: Bool = false
    ) -> some View {
      modifier(IdealWidth(lines, style, tabular: tabular))
    }
  }
#endif
