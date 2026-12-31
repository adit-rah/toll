#if canImport(SwiftUI)
  import Look
  import StageRules
  import SwiftUI

  extension View {
    /// Stands under words of a style, `gap` from the line they stand on to the top of its own capitals.
    /// What isn't words has no style, and begins at its edge.
    func under(_ above: TypeStyle, by gap: Gap, as own: TypeStyle?) -> some View {
      modifier(InkGap(gap: gap, above: above, own: own))
    }
  }

  extension Say {
    func under(_ above: TypeStyle, by gap: Gap = .lines) -> some View {
      under(above, by: gap, as: style)
    }
  }

  private struct InkGap: ViewModifier {
    let gap: Gap
    let above: TypeStyle
    let own: TypeStyle?
    @Environment(\.dynamicTypeSize) private var size

    func body(content: Content) -> some View {
      let text = TextSize(size)
      content.padding(
        .top,
        own.map { gap.between(above, $0, text) } ?? gap.between(above.emptyUnder(at: text), 0))
    }
  }
#endif
