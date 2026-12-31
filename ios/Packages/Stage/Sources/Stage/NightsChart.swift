#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// Many nights, each a dot with its line, too many to name. Their usual start and end stand beside
  /// them, each at its own end, so the chart needs no other key.
  struct NightsChart: View {
    let chart: Chart
    let context: Context

    private static let tall = 176.0
    private static let wide = 186.0
    private static let dot = 6.6
    private static let line = 2.5
    /// The usual start is this far down, and the usual end as far up, beside the numbers.
    private static let inset = 32.0
    private static let apart = 9.0

    var body: some View {
      if chart.series.isEmpty {
        nights.frame(height: Self.tall)
      } else if Fit.nightsBesideTimes(width: context.width, context.text) {
        HStack(alignment: .top, spacing: Self.apart) {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(chart.series.enumerated()), id: \.offset) { index, series in
              if index > 0 { Spacer(minLength: 0) }
              time(series)
            }
          }
          .layoutPriority(1)
          Spacer(minLength: 0)
          nights.frame(maxWidth: Self.wide)
        }
        .frame(height: Self.tall)
      } else {
        VStack(alignment: .leading, spacing: Metrics.Space.far) {
          ForEach(Array(chart.series.enumerated()), id: \.offset) { _, series in time(series) }
          nights.frame(height: Self.tall)
        }
      }
    }

    private func time(_ series: Chart.Series) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        Say(series.name, .small).foregroundStyle(context.secondInk)
        if let value = series.value {
          BigNumberText(value, .number).under(.small, by: .blocks, as: .number)
        }
      }
    }

    private var nights: some View {
      GeometryReader { space in
        let count = chart.marks.count
        let step = count > 1 ? (space.size.width - Self.dot) / Double(count - 1) : 0
        ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
          if let from = mark.from {
            let x = Self.dot / 2 + Double(index) * step
            let top = y(from, in: space.size.height)
            if let to = mark.to {
              let end = y(to, in: space.size.height)
              Capsule().fill(Colors.dataFirst.color.opacity(ChartSizes.through))
                .frame(width: Self.line, height: max(0, end - top))
                .position(x: x, y: (top + end) / 2)
            }
            Circle().fill(Colors.dataFirst.color).frame(width: Self.dot, height: Self.dot)
              .position(x: x, y: top)
          }
        }
      }
    }

    /// The usual start and end are the two lines. A night far from them stops at the chart's edge.
    private func y(_ value: Int, in height: Double) -> Double {
      let ends =
        chart.lines.isEmpty
        ? chart.marks.flatMap { [$0.from, $0.to] }.compactMap { $0 } : chart.lines.map(\.at)
      let low = Double(ends.min() ?? 0)
      let high = max(low + 1, Double(ends.max() ?? 1))
      let place = Self.inset + (Double(value) - low) / (high - low) * (height - Self.inset * 2)
      return min(max(place, Self.dot / 2), height - Self.dot / 2)
    }
  }
#endif
