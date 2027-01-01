#if canImport(SwiftUI)
  import Look
  import StageRules
  import SwiftUI

  /// Words that may be wider than their place, drawn the first way whose widest piece fits: held
  /// together at the person's size, then breaking as usual, then the same a size down. iPhone draws
  /// that one alone. The widths come from the font, so nothing else has to be laid out to know them.
  struct WholeText: View {
    let words: String
    let style: TypeStyle
    let tabular: Bool
    let size: DynamicTypeSize

    var body: some View {
      let held = WholeWords.held(words, TextSize(size))
      let texts = held == words ? [words] : [held, words]
      let ways = WholeWords.sizes(TextSize(size)).flatMap { step in texts.map { ($0, step) } }
      ViewThatFits(in: .horizontal) {
        // `OneWay.init` and no closure: iPhone asks for these while it lays out, away from the main
        // thread, and a closure written here belongs to that and stops the app.
        ForEach(
          ways.enumerated().map {
            Way(id: $0, words: $1.0, size: $1.1, style: style, tabular: tabular)
          }, content: OneWay.init)
      }
      // Whoever asks for no width at all gets the words on one line.
      .ideallyAsWide(as: WholeWords.lines(words), style, tabular: tabular)
    }
  }

  /// Known by its place, so a new time changes the words there and isn't another view.
  private struct Way: Identifiable, Sendable {
    let id: Int
    let words: String
    let size: TextSize
    let style: TypeStyle
    let tabular: Bool
  }

  private struct OneWay: View {
    let way: Way

    nonisolated init(_ way: Way) { self.way = way }

    var body: some View {
      Text(way.words)
        .typeStyle(way.style, tabular: way.tabular)
        .fixedSize(horizontal: false, vertical: true)
        .ideallyAsWide(as: WholeWords.pieces(way.words), way.style, tabular: way.tabular)
        .dynamicTypeSize(DynamicTypeSize(way.size))
    }
  }
#endif
