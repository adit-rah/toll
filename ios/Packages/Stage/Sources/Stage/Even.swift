#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  extension View {
    /// Its lines are about as long as each other. It's as tall as it was, so nothing else moves. The
    /// largest words are left alone: a line holds two or three of them.
    func evenLines(_ text: TextSize) -> some View {
      Even(isOn: !text.isAccessibility) { self }
    }
  }

  /// Around one piece of words.
  private struct Even: SwiftUI.Layout {
    let isOn: Bool

    /// The widths found, by the width there was. Emptied by iPhone when the words change.
    func makeCache(subviews: Subviews) -> [CGFloat: CGFloat] { [:] }

    func sizeThatFits(
      proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]
    ) -> CGSize {
      guard let words = subviews.first else { return .zero }
      guard isOn, let full = proposal.width, full.isFinite else {
        return words.sizeThatFits(proposal)
      }
      let even = cache[full] ?? EvenLines.width(in: full) { height(words, $0) }
      cache[full] = even
      guard even < full else { return words.sizeThatFits(proposal) }
      return CGSize(width: even, height: height(words, even))
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
      cache: inout [CGFloat: CGFloat]
    ) {
      subviews.first?.place(
        at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }

    private func height(_ words: LayoutSubview, _ width: Double) -> Double {
      words.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }
  }
#endif
