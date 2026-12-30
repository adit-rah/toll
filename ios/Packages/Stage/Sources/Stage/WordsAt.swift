#if canImport(SwiftUI)
  import Look
  import StageRules
  import SwiftUI

  /// Where the words are in what scrolls, for the edge to cut through them.
  struct WordsAt: PreferenceKey {
    static let space = "what-scrolls"
    static let defaultValue: [Cut.Words] = []

    static func reduce(value: inout [Cut.Words], nextValue: () -> [Cut.Words]) {
      value += nextValue()
    }
  }

  /// Where the controls and pictures are, so a gap at the edge is told from something cut.
  struct ThingsAt: PreferenceKey {
    static let defaultValue: [Cut.Span] = []

    static func reduce(value: inout [Cut.Span], nextValue: () -> [Cut.Span]) {
      value += nextValue()
    }
  }

  extension View {
    /// Marks a control or a picture. `blank` is what's drawn empty at its top and bottom.
    func cutsAsSeen(blank: Double = 0) -> some View {
      background {
        GeometryReader { thing in
          let frame = thing.frame(in: .named(WordsAt.space))
          Color.clear.preference(
            key: ThingsAt.self,
            value: [Cut.Span(top: frame.minY + blank, height: frame.height - 2 * blank)])
        }
      }
    }
  }

  struct WordsMeasured: ViewModifier {
    @ScaledMetric private var line: CGFloat

    init(style: TypeStyle) {
      let textStyle: Font.TextStyle =
        switch style.scalesWith {
        case .largeTitle: .largeTitle
        case .title: .title
        case .title2: .title2
        case .title3: .title3
        case .body: .body
        case .subheadline: .subheadline
        }
      _line = ScaledMetric(wrappedValue: style.lineHeight, relativeTo: textStyle)
    }

    func body(content: Content) -> some View {
      content.background {
        GeometryReader { words in
          let frame = words.frame(in: .named(WordsAt.space))
          Color.clear.preference(
            key: WordsAt.self,
            value: [Cut.Words(top: frame.minY, height: frame.height, line: line)])
        }
      }
    }
  }
#endif
