#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// Back or Close, top left, which page of how many, and a page's small button at the right.
  struct WayOutBar: View {
    let way: Page.WayOut
    let step: Phrase?
    var corner: PageButton?
    let context: Context
    let ink: Color
    /// Where on the screen it begins.
    let top: Double
    let leave: () -> Void

    var body: some View {
      let shared = SharedWords()
      HStack(spacing: Metrics.Space.near) {
        Button(action: leave) {
          Image(systemName: way == .back ? "chevron.left" : "xmark")
            .imageScale(.large)
            .font(.system(.callout, weight: .semibold))
            .frame(width: Metrics.tap, height: Metrics.tap, alignment: .leading)
        }
        .buttonStyle(Pressed())
        // A larger arrow would take the words' room. Touch and hold shows its name large.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel((way == .back ? shared.back : shared.close).voice)
        .accessibilityShowsLargeContentViewer {
          Text((way == .back ? shared.back : shared.close).text)
        }
        .skyWords(measured, isOn: true)
        // With its arrow, not after the room a thumb needs around it.
        if let step {
          Say(step, .small).skyWords(measured, isOn: true).padding(.leading, -Fit.stepPull(way))
        }
        Spacer(minLength: 0)
        if let corner {
          PageButtonView(button: corner, context: context, flush: true)
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .skyWords(measured, isOn: true)
        }
      }
      .foregroundStyle(ink)
      .padding(.horizontal, Metrics.margin)
      .coordinateSpace(.named(Self.space))
    }

    nonisolated private static let space = "way out"

    /// The light and everything small in the window keep out from behind it.
    private var measured: @Sendable (GeometryProxy) -> CGRect {
      { [top] in $0.frame(in: .named(Self.space)).offsetBy(dx: 0, dy: top) }
    }
  }

  /// Black until the next touch.
  struct BlackOver: View {
    let back: () -> Void

    var body: some View {
      let words = StageWords().tapToBringBack
      Button(action: back) {
        ZStack(alignment: .bottom) {
          Colors.leftAlone.color.ignoresSafeArea()
          Say(words, .small)
            .foregroundStyle(Hour.locked.secondText.color)
            .padding(.bottom, Metrics.Space.further)
        }
      }
      .buttonStyle(.plain)
      .transition(.opacity)
      .accessibilityLabel(words.voice)
    }
  }
#endif
