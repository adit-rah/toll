#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// The four tabs on a ground of their own, so nothing under them shows through their words. Drawn,
  /// because iPhone's bar is glass whatever color it's given, and bends the words as its mark slides.
  struct TabBar: View {
    let current: Page.Tab
    let palette: Palette
    /// How the block gets to another tab. Nil is at once, for someone who asked for less movement.
    let slides: Animation?
    /// How its colors get to another hour, while the light moves.
    let hourTurns: Animation?
    let show: (Page.Tab) -> Void

    var body: some View {
      let shared = SharedWords()
      let names = [shared.tonight, shared.sleep, shared.friends, shared.settings]
      HStack(spacing: 0) {
        ForEach(Array(zip(Page.Tab.allCases, names)), id: \.0) { tab, name in
          let chosen = tab == current
          Button {
            show(tab)
          } label: {
            // Two of them, one over the other: words given another color change at once, and their
            // picture after them.
            ZStack {
              face(tab, name).foregroundStyle(palette.secondText.color).opacity(chosen ? 0 : 1)
              face(tab, name).foregroundStyle(palette.text.color).opacity(chosen ? 1 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule())
          }
          .buttonStyle(Pressed())
          // On the button itself, so that its picture isn't an element of its own.
          .accessibilityLabel(name.voice)
          .accessibilityAddTraits(chosen ? .isSelected : [])
          .accessibilityShowsLargeContentViewer {
            TabSign(tab: tab).large
            Text(name.text)
          }
        }
      }
      .background { block }
      .padding(Metrics.Tabs.inside)
      .background { Capsule().fill(palette.bar.color).animation(hourTurns, value: palette) }
      // Four words can't grow without end. Touch and hold shows each one large.
      .dynamicTypeSize(...DynamicTypeSize.xxLarge)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isTabBar)
      // The block, the pictures and the words change as one, whichever way the page itself goes.
      .animation(slides, value: current)
    }

    private func face(_ tab: Page.Tab, _ name: Phrase) -> some View {
      VStack(spacing: Metrics.Tabs.underPicture) {
        TabSign(tab: tab)
        Say(name, .tab).lineLimit(1).minimumScaleFactor(0.7)
      }
    }

    /// One block that goes from tab to tab, and not one behind each, or two are lit on the way.
    private var block: some View {
      GeometryReader { room in
        let tabs = Page.Tab.allCases
        let width = room.size.width / Double(tabs.count)
        Capsule().fill(palette.block.color).animation(hourTurns, value: palette)
          .frame(width: width)
          .padding(.leading, width * Double(tabs.firstIndex(of: current) ?? 0))
      }
    }
  }
#endif
