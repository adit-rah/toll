#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// Back or Close, top left, and which page of how many.
  struct WayOutBar: View {
    let way: Page.WayOut
    let step: Phrase?
    let ink: Color
    let leave: () -> Void

    var body: some View {
      let shared = SharedWords()
      HStack(spacing: 12) {
        Button(action: leave) {
          Image(systemName: way == .back ? "chevron.left" : "xmark")
            .imageScale(.large)
            .fontWeight(.medium)
            .frame(width: Metrics.tap, height: Metrics.tap, alignment: .leading)
        }
        .buttonStyle(Pressed())
        // A larger arrow would take the words' room. Touch and hold shows its name large.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel((way == .back ? shared.back : shared.close).voice)
        .accessibilityShowsLargeContentViewer {
          Text((way == .back ? shared.back : shared.close).text)
        }
        if let step { Say(step, .small) }
        Spacer(minLength: 0)
      }
      .foregroundStyle(ink)
      .padding(.horizontal, Metrics.margin)
    }
  }

  /// Words only. The current one is bold with a line above it.
  struct TabBar: View {
    let current: Page.Tab
    let ink: Color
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
            VStack(spacing: 0) {
              Rectangle().fill(chosen ? ink : .clear).frame(height: 2)
              Say(name, .small)
                .fontWeight(chosen ? .bold : .regular)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: Metrics.tap)
            }
            .padding(.horizontal, 6)
          }
          .buttonStyle(Pressed())
          .accessibilityAddTraits(chosen ? .isSelected : [])
          .accessibilityShowsLargeContentViewer { Text(name.text) }
        }
      }
      .foregroundStyle(ink)
      .padding(.horizontal, Metrics.margin - 8)
      // Four words can't grow without end. Touch and hold shows each one large.
      .dynamicTypeSize(...DynamicTypeSize.xxLarge)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isTabBar)
    }
  }
#endif
