#if os(macOS)
  import AppKit
  import Look
  import SwiftUI
  import Testing

  /// Only a Mac draws words, so these don't run on Linux.
  @MainActor @Suite struct TypeWidthTests {
    private func width(_ view: some View) -> Double {
      NSHostingView(rootView: view.fixedSize()).fittingSize.width
    }

    @Test(arguments: [TypeStyle.title, .number, .small, .name], [false, true])
    func theFontSaysHowWideWordsAreDrawn(_ style: TypeStyle, tabular: Bool) {
      for words in ["Notifications", "11:10\u{a0}pm", "+44\u{a0}(0)20", "Å"] {
        let drawn = width(Text(words).typeStyle(style, tabular: tabular))
        let known = width(
          Color.clear.ideallyAsWide(as: [words, "i"], style, tabular: tabular).frame(height: 1))
        #expect(known <= drawn && known >= drawn - 1, "\(words): \(known), \(drawn)")
      }
    }

    /// Where it broke in two, everything over it stood 26 points higher.
    @Test func theLineOnWhenAppsLockIsOneLineOnTheDrawnPhone() {
      let page = 393 - 2 * Metrics.margin
      for time in ["11:10", "10:40", "12:00"] {
        let words = "Apps lock 30\u{a0}min before you sleep, at \(time)\u{a0}pm."
        #expect(width(Text(words).typeStyle(.small)) <= page, "\(time)")
      }
    }

    @Test func theFirstThatFitsIsDrawn() {
      let view = ViewThatFits(in: .horizontal) {
        ForEach(["Notifications", "News"], id: \.self) {
          Text($0).typeStyle(.title).ideallyAsWide(as: [$0], .title)
        }
      }
      let room = width(Text("News").typeStyle(.title)) + 4
      let drawn = NSHostingView(rootView: view.frame(width: room)).fittingSize
      #expect(drawn.height < 60)
    }
  }
#endif
