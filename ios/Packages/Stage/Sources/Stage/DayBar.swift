#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// Work, free time and the rest. Each has its own fill and its own row beside it.
  struct DaySwatch: View {
    let kind: DaySlice.Kind
    let context: Context

    private static let corner = 3.0

    var body: some View {
      RoundedRectangle(cornerRadius: Self.corner).fill(DayColors.fill(kind, context))
        .frame(width: ChartSizes.square, height: ChartSizes.square)
        .accessibilityHidden(true)
    }
  }

  @MainActor enum DayColors {
    static func fill(_ kind: DaySlice.Kind, _ context: Context) -> Color {
      switch kind {
      case .work: Colors.dataSecond.color
      case .free: Colors.dataFirst.color
      case .other: context.palette.outline.color
      }
    }
  }

  struct DayBarView: View {
    let slices: [DaySlice]
    let from: Phrase
    let to: Phrase
    let context: Context

    private static let tall = 56.0
    private static let corner = 8.0

    var body: some View {
      let total = Double(max(1, slices.reduce(0) { $0 + $1.minutes }))
      VStack(spacing: Metrics.Space.close) {
        GeometryReader { space in
          let room = space.size.width - Double(max(0, slices.count - 1)) * Metrics.Space.hair
          HStack(spacing: Metrics.Space.hair) {
            ForEach(Array(slices.enumerated()), id: \.offset) { _, slice in
              RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
                .fill(DayColors.fill(slice.kind, context))
                .overlay {
                  if let label = slice.label {
                    ViewThatFits(in: .horizontal) {
                      Say(label, .small).fixedSize().foregroundStyle(Colors.onMainButton.color)
                      Color.clear
                    }
                  }
                }
                .frame(width: room * Double(slice.minutes) / total)
            }
          }
        }
        .frame(height: Self.tall)
        HStack {
          Say(from, .small)
          Spacer()
          Say(to, .small)
        }
        .foregroundStyle(context.secondInk)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Reading.sentence([from] + slices.map(\.label) + [to]))
    }
  }
#endif
