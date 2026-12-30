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
        #expect(known >= drawn - 0.5 && known <= drawn * 1.05 + 1, "\(words): \(known), \(drawn)")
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
