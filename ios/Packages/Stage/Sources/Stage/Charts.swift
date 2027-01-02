#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// Of the charts alone, in points at the usual text size.
  enum ChartSizes {
    /// From the first line to the last, and the room a dot on either of them needs.
    static let tall = 166.0
    static let inset = 8.0
    static let mark = 14.0
    static let square = 12.0
    /// From falling asleep to waking, behind its dot.
    static let night = 4.0
    static let through = 0.32
    /// The first and last dots stand this far in.
    static let ends = 12.0
    /// Under the last line, to the letters' own room.
    static let toLetters = 16.0
    static let bandCorner = 6.0
    static let barCorner = 4.0
    static let squareCorner = 2.0
    static let tallestBar = 146.0
    static let betweenBars = 6.0

    static func dotSize(second: Bool) -> Double { second ? square : mark }
  }

  /// Later is lower. All of it is plain shapes, and the whole chart is read out as one sentence.
  struct ChartView: View {
    let chart: Chart
    let context: Context
    /// How much of the width the lines' names take, down the side.
    @ScaledMetric(relativeTo: .subheadline) private var names = 74.0
    @ScaledMetric(relativeTo: .subheadline) private var letters = 20.0
    @ScaledMetric(relativeTo: .body) var valueSize = 17.0
    @ScaledMetric(relativeTo: .body) var valueHeight = 24.0

    /// The outermost lines are the chart's edges, unless a mark is past them.
    private var range: ClosedRange<Double> {
      var values =
        chart.marks.flatMap { [$0.from, $0.to].compactMap { $0 } } + chart.lines.map(\.at)
        + chart.series.compactMap(\.average)
      if let band = chart.band { values += [band.lowerBound, band.upperBound] }
      let low = Double(values.min() ?? 0)
      let high = Double(values.max() ?? 1)
      // One time alone still needs somewhere to stand.
      return high > low ? low...high : (low - 1)...(high + 1)
    }

    func y(_ value: Int, in height: Double) -> Double {
      let share = (Double(value) - range.lowerBound) / (range.upperBound - range.lowerBound)
      return ChartSizes.inset + share * (height - ChartSizes.inset * 2)
    }

    static let plot = ChartSizes.tall + ChartSizes.inset * 2

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        switch chart.kind {
        case .dots where chart.series.contains(where: { $0.average != nil }): compared
        case .dots: dots
        case .nights: NightsChart(chart: chart, context: context)
        case .bars: bars
        }
        if chart.kind == .dots, !chart.series.isEmpty,
          !chart.series.contains(where: { $0.average != nil })
        {
          legend.padding(.top, Metrics.Space.medium)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(chart.spoken.voice)
      // An empty one has nothing to say.
      .accessibilityHidden(chart.spoken.voice.isEmpty)
    }

    var side: Double { min(names, context.width * 0.35) }

    /// Each line's name, beside its line.
    var lineNames: some View {
      GeometryReader { space in
        ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
          Say(line.label, .small)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(context.secondInk)
            .frame(width: space.size.width, alignment: .leading)
            .position(x: space.size.width / 2, y: y(line.at, in: space.size.height))
        }
      }
    }

    func lines(_ size: CGSize) -> some View {
      ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
        context.palette.line.color.frame(height: Metrics.Row.line)
          .offset(y: y(line.at, in: size.height))
      }
    }

    private var dots: some View {
      VStack(spacing: ChartSizes.toLetters - ChartSizes.inset) {
        HStack(spacing: 0) {
          if !chart.lines.isEmpty { lineNames.frame(width: side) }
          GeometryReader { space in
            if let band = chart.band { self.band(band, space.size) }
            lines(space.size)
            ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
              if let from = mark.from {
                one(
                  mark, from: y(from, in: space.size.height),
                  to: mark.to.map { y($0, in: space.size.height) }
                )
                .position(x: x(index, in: space.size.width), y: space.size.height / 2)
              }
            }
          }
        }
        .frame(height: Self.plot)
        if chart.marks.contains(where: { $0.label != nil }) {
          GeometryReader { space in
            ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
              if let label = mark.label {
                Say(label, .small)
                  .minimumScaleFactor(0.5)
                  .foregroundStyle(context.secondInk)
                  .position(x: x(index, in: space.size.width), y: space.size.height / 2)
              }
            }
          }
          .frame(height: letters)
          .padding(.leading, chart.lines.isEmpty ? 0 : side)
        }
      }
    }

    private func band(_ band: ClosedRange<Int>, _ size: CGSize) -> some View {
      let top = y(band.lowerBound, in: size.height)
      return RoundedRectangle(cornerRadius: ChartSizes.bandCorner)
        .fill(context.palette.block.color)
        .frame(height: max(0, y(band.upperBound, in: size.height) - top))
        .offset(y: top)
    }

    /// A dot, with the night after it where that's known.
    private func one(_ mark: Chart.Mark, from: Double, to: Double?) -> some View {
      let size = ChartSizes.dotSize(second: mark.second)
      return ZStack(alignment: .top) {
        if let to, to > from {
          Capsule().fill(Self.color(second: mark.second).opacity(ChartSizes.through))
            .frame(width: ChartSizes.night, height: to - from)
            .offset(y: from)
        }
        Self.swatch(second: mark.second).frame(width: size, height: size)
          .offset(y: from - size / 2)
      }
      .frame(width: ChartSizes.mark, height: Self.plot, alignment: .top)
    }

    /// The first and last dots are a little in from each end.
    private func x(_ index: Int, in width: Double) -> Double {
      let count = chart.marks.count
      guard count > 1 else { return width / 2 }
      return ChartSizes.ends + (width - ChartSizes.ends * 2) * Double(index) / Double(count - 1)
    }
  }
#endif
