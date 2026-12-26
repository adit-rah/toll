#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// A widget as it will look, on its window.
  struct WidgetView: View {
    let message: Message
    let wide: Bool
    let context: Context

    nonisolated private static let space = "widget"

    @State private var width = 0.0
    @State private var words: [Int: CGRect] = [:]
    @State private var pressed: [Int: CGRect] = [:]

    var body: some View {
      let time = message.detail.map(Fit.isTime) ?? false
      VStack(alignment: .leading, spacing: time ? 0 : 2) {
        kept(0, Say(message.title, time ? .name : .heading))
        if let detail = message.detail { kept(1, Say(detail, time ? .title : .small)) }
        Spacer(minLength: 16)
        buttonsRow
      }
      .foregroundStyle(Colors.text.color)
      .padding(Metrics.widgetMargin)
      .frame(width: wide ? nil : 158, alignment: .leading)
      .frame(
        maxWidth: wide ? .infinity : nil, minHeight: Fit.sampleHeight(screen: context.screen),
        alignment: .topLeading
      )
      // Never stretched to fill a short page.
      .fixedSize(horizontal: false, vertical: true)
      .onGeometryChange(for: Double.self) {
        $0.size.width
      } action: {
        width = $0
      }
      .coordinateSpace(.named(Self.space))
      .background(window.accessibilityHidden(true))
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .accessibilityElement(children: .combine)
    }

    private var window: AnyView {
      context.window(
        nil, false, words.keys.sorted().compactMap { words[$0] },
        pressed.keys.sorted().compactMap { pressed[$0] })
    }

    /// Words stop before the light, and the window is told where they are.
    private func kept(_ index: Int, _ say: Say) -> some View {
      let room =
        width > 0
        ? Fit.wordsOnCard(width: width, lightAt: lightAt) : Double.infinity
      return
        say
        .onGeometryChange(for: CGRect.self) {
          $0.frame(in: .named(Self.space))
        } action: {
          words[index] = $0
        }
        .frame(maxWidth: room, alignment: .leading)
    }

    private var lightAt: Double {
      context.now.window.rawValue == "rain"
        ? Metrics.Light.centerOnTheRainyStreet : StageNumbers.lightOnCard
    }

    @ViewBuilder private var buttonsRow: some View {
      if !message.buttons.isEmpty {
        let layout =
          context.text.isAccessibility
          ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
          ForEach(Array(message.buttons.enumerated()), id: \.offset) { index, button in
            Say(button.label, .small)
              .foregroundStyle(index == 0 ? Colors.onMainButton.color : Colors.text.color)
              .padding(.horizontal, 12)
              .frame(maxWidth: .infinity, minHeight: 36)
              .background {
                if index == 0 {
                  RoundedRectangle(cornerRadius: 12).fill(Colors.mainButton.color)
                } else {
                  Outline(color: Colors.text.opacity(0.33).color, corner: 12)
                }
              }
              .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(Self.space))
              } action: {
                pressed[index] = $0
              }
          }
        }
      }
    }
  }
#endif
