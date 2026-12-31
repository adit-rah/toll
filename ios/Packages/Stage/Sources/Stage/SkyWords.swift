#if canImport(SwiftUI)
  import StageRules
  import SwiftUI

  /// Where the page on show put its words, in the screen's points.
  struct SkyFrames: Equatable {
    /// Each piece by itself, so a light can sit beside a short title.
    var words: [CGRect] = []
    var land: MeasuredLand?

    /// How far a page with a view, longer than its room, has gone up under the finger.
    var scrolled = 0.0

    var landBegins: Double? { land?.begins }
    var wordsEnd: Double? { words.map { Double($0.maxY) }.max() }
  }

  private struct SkyWords: PreferenceKey {
    static let defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
      value += nextValue()
    }
  }

  extension View {
    func skyWords(
      _ measured: @escaping @Sendable (GeometryProxy) -> CGRect, isOn: Bool
    ) -> some View {
      background {
        GeometryReader {
          Color.clear.preference(key: SkyWords.self, value: isOn ? [measured($0)] : [])
        }
      }
    }

    func skyWords(into frames: Binding<SkyFrames>) -> some View {
      onPreferenceChange(SkyWords.self) { words in frames.wrappedValue.words = words }
    }
  }
#endif
