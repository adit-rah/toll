#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// A stretch of an evening, and in it the piece the page is about.
  struct TimeBarView: View {
    let bar: TimeBar
    let context: Context

    private func share(_ date: Date) -> Double {
      let whole = bar.to.timeIntervalSince(bar.from)
      return whole > 0 ? min(1, max(0, date.timeIntervalSince(bar.from) / whole)) : 0
    }

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Space.close) {
        // At the largest text its words stand above the bar, where they can grow.
        if context.text.isAccessibility {
          Say(bar.label, .small).foregroundStyle(context.secondInk)
        }
        GeometryReader { space in
          let width = space.size.width
          let start = share(bar.piece.start) * width
          let length = max(Metrics.tap, share(bar.piece.end) * width - start)
          ZStack(alignment: .leading) {
            box(context.palette.block.color, width: width)
            if let lock = bar.lock {
              box(context.palette.block.color, width: (1 - share(lock)) * width)
                .overlay {
                  Padlock().dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                .offset(x: share(lock) * width)
            }
            box(Colors.dataFirst.color, width: length)
              .overlay {
                // Left out where it doesn't fit: half a word says nothing, and VoiceOver has it.
                ViewThatFits(in: .horizontal) {
                  if !context.text.isAccessibility {
                    Text(bar.label.text).typeStyle(.small).lineLimit(1).fixedSize()
                      .padding(.horizontal, Metrics.Space.tight)
                  }
                  Color.clear.frame(width: 0, height: 0)
                }
                .frame(width: length)
                .foregroundStyle(Colors.onMainButton.color)
                // The bar doesn't grow with the text, so neither does what's on it past this.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
              }
              .offset(x: start)
          }
        }
        .frame(height: 48)
        HStack {
          ForEach(Array(bar.marks.enumerated()), id: \.offset) { index, mark in
            if index > 0 { Spacer(minLength: Metrics.Space.tight) }
            Say(mark, .small)
          }
        }
        .foregroundStyle(context.secondInk)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Reading.sentence([bar.label] + bar.marks))
    }

    private func box(_ color: Color, width: Double) -> some View {
      RoundedRectangle(cornerRadius: Metrics.Corner.control, style: .continuous).fill(color)
        .frame(width: max(0, width))
    }
  }
#endif
