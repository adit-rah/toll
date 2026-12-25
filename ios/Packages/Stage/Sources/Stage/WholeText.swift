#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// Words that may be wider than their place. Every way of drawing them is laid out beside a
  /// measure of its widest piece, and the first that fits is the one seen: held together at the
  /// person's size, then breaking as usual, then the same a size down.
  struct WholeText: View {
    let words: String
    let style: TypeStyle
    let tabular: Bool
    let size: DynamicTypeSize

    var body: some View {
      let held = WholeWords.held(words)
      let ways = held == words ? [words] : [held, words]
      FirstWhole {
        ForEach(WholeWords.sizes(TextSize(size)), id: \.self) { step in
          ForEach(ways, id: \.self) { way in
            drawn(way, step)
            drawn(WholeWords.pieces(way), step).fixedSize()
          }
        }
      }
    }

    private func drawn(_ words: String, _ step: TextSize) -> some View {
      Text(words)
        .typeStyle(style, tabular: tabular)
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(DynamicTypeSize(step))
    }
  }

  /// Takes pairs of words and their measure, and shows one of the words.
  private struct FirstWhole: Layout {
    private func shown(_ proposal: ProposedViewSize, _ subviews: Subviews) -> LayoutSubview? {
      let pairs = subviews.count / 2
      guard pairs > 0 else { return nil }
      // Asked for its own size, or its smallest, it answers as the words would at the person's size.
      guard let width = proposal.width, width > 0, width.isFinite else { return subviews[0] }
      let widest = (0..<pairs).map { Double(subviews[$0 * 2 + 1].sizeThatFits(.unspecified).width) }
      return subviews[WholeWords.first(widest: widest, in: width) * 2]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      shown(proposal, subviews)?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      let seen = shown(proposal, subviews)
      for view in subviews {
        // A layout can't hide what it doesn't show, so that goes far off the page.
        let x = view == seen ? bounds.minX : bounds.minX - 100_000
        view.place(at: CGPoint(x: x, y: bounds.minY), proposal: proposal)
      }
    }

    /// So a row lines up with the line that's seen, not with one that was only measured.
    func explicitAlignment(
      of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
      subviews: Subviews, cache: inout ()
    ) -> CGFloat? {
      shown(proposal, subviews).map { bounds.minY + $0.dimensions(in: proposal)[guide] }
    }
  }
#endif
