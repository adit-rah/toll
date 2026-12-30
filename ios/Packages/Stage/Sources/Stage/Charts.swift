#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// Of the charts alone.
  enum ChartSizes {
    static let tall = 140.0
    static let mark = 12.0
    /// The first and last dots stand this far in.
    static let ends = 20.0
    static let bandCorner = 6.0
    static let barCorner = 4.0
    static let squareCorner = 2.0
    static let swatchCorner = 3.0
    static let sliceCorner = 8.0
    static let tallestBar = 146.0
    static let betweenBars = 6.0
  }

  /// Later is lower for dots, and further right for nights. All of it is plain shapes.
  struct ChartView: View {
    let chart: Chart
    let context: Context
    @ScaledMetric(relativeTo: .subheadline) var labelWidth = 64.0
    @ScaledMetric(relativeTo: .subheadline) private var labelHeight = 20.0
    @ScaledMetric(relativeTo: .body) var valueSize = 17.0
    @ScaledMetric(relativeTo: .body) var valueHeight = 24.0

    private var range: ClosedRange<Double> {
      var values =
        chart.marks.flatMap { [$0.from, $0.to].compactMap { $0 } } + chart.lines.map(\.at)
        + chart.series.compactMap(\.average)
      if let band = chart.band { values += [band.lowerBound, band.upperBound] }
      let low = Double(values.min() ?? 0)
      let high = Double(values.max() ?? 1)
      // Nights run from margin to margin: no line has a name at either side. One time alone still
      // needs somewhere to stand.
      let room = chart.kind == .nights ? (high > low ? 0 : 1) : max(10, (high - low) * 0.08)
      return (low - room)...(high + room)
    }

    func share(_ value: Int) -> Double {
      (Double(value) - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Space.close) {
        switch chart.kind {
        case .dots where chart.series.contains(where: { $0.average != nil }): compared
        case .dots: dots
        case .nights: nights
        case .bars: bars
        }
        if !chart.series.isEmpty, !chart.series.contains(where: { $0.average != nil }) { legend }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(chart.spoken.voice)
    }

    /// How much of the width the lines' names take, down the side.
    var side: Double { min(labelWidth, context.width * 0.35) }

    /// Each line's name, beside its line.
    func lineLabels(_ alignment: Alignment = .center) -> some View {
      GeometryReader { space in
        ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
          Say(line.label, .small)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: space.size.width, alignment: alignment)
            .position(x: space.size.width / 2, y: share(line.at) * space.size.height)
        }
      }
    }

    func lines(_ size: CGSize) -> some View {
      ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
        context.palette.rowLine.color.frame(height: 1).offset(y: share(line.at) * size.height)
      }
    }

    private var dots: some View {
      VStack(spacing: Metrics.Space.close) {
        HStack(spacing: 0) {
          lineLabels().frame(width: side)
          GeometryReader { space in
            if let band = chart.band {
              let top = share(band.lowerBound) * space.size.height
              RoundedRectangle(cornerRadius: ChartSizes.bandCorner).fill(
                context.palette.rowLine.color
              )
              .frame(height: max(0, share(band.upperBound) * space.size.height - top))
              .offset(y: top)
            }
            lines(space.size)
            ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
              if let from = mark.from {
                swatch(second: mark.second).frame(width: ChartSizes.mark, height: ChartSizes.mark)
                  .position(x: x(index, in: space.size.width), y: share(from) * space.size.height)
              }
            }
          }
        }
        .frame(height: ChartSizes.tall)
        .cutsAsSeen()
        GeometryReader { space in
          ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
            if let label = mark.label {
              Say(label, .small)
                .minimumScaleFactor(0.5)
                .position(x: x(index, in: space.size.width), y: space.size.height / 2)
            }
          }
        }
        .frame(height: labelHeight)
        .padding(.leading, side)
      }
    }

    /// The first and last dots are a little in from each end.
    private func x(_ index: Int, in width: Double) -> Double {
      let count = chart.marks.count
      guard count > 1 else { return width / 2 }
      return ChartSizes.ends + (width - ChartSizes.ends * 2) * Double(index) / Double(count - 1)
    }

    private var nights: some View {
      VStack(spacing: Metrics.Space.close) {
        GeometryReader { space in
          let row = space.size.height / Double(max(1, chart.marks.count))
          ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
            if let from = mark.from, let to = mark.to {
              let height = max(2, row * 0.5)
              RoundedRectangle(cornerRadius: mark.second ? 0 : height / 2)
                .fill((mark.second ? Colors.dataSecond : Colors.dataFirst).color)
                .frame(width: max(0, (share(to) - share(from)) * space.size.width), height: height)
                .offset(x: share(from) * space.size.width, y: (Double(index) + 0.25) * row)
            }
          }
          ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
            context.ink.frame(width: 2).offset(x: share(line.at) * space.size.width - 1)
          }
        }
        .frame(height: ChartSizes.tall)
        .cutsAsSeen()
        if chart.lines.contains(where: { !$0.label.text.isEmpty }) { nightNames }
      }
    }

    private var nightNames: some View {
      GeometryReader { space in
        ForEach(Array(chart.lines.enumerated()), id: \.offset) { _, line in
          let half = min(labelWidth * 1.3, space.size.width / 2) / 2
          Say(line.label, .small)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: half * 2)
            .position(
              x: min(space.size.width - half, max(half, share(line.at) * space.size.width)),
              y: space.size.height / 2)
        }
      }
      .frame(height: labelHeight)
    }
  }

  /// Work, free time and the rest. Each has its own fill and its own row beside it.
  struct DaySwatch: View {
    let kind: DaySlice.Kind
    let context: Context

    var body: some View {
      RoundedRectangle(cornerRadius: ChartSizes.swatchCorner).fill(DayColors.fill(kind, context))
        .overlay {
          if kind == .other { Outline(color: context.ink, corner: ChartSizes.swatchCorner) }
        }
        .frame(width: ChartSizes.mark, height: ChartSizes.mark)
        .accessibilityHidden(true)
    }
  }

  @MainActor enum DayColors {
    static func fill(_ kind: DaySlice.Kind, _ context: Context) -> Color {
      switch kind {
      case .work: Colors.dataSecond.color
      case .free: Colors.dataFirst.color
      case .other: context.palette.rowLine.color
      }
    }
  }

  struct DayBarView: View {
    let slices: [DaySlice]
    let from: Phrase
    let to: Phrase
    let context: Context

    var body: some View {
      let total = Double(max(1, slices.reduce(0) { $0 + $1.minutes }))
      VStack(spacing: Metrics.Space.close) {
        GeometryReader { space in
          let room = space.size.width - Double(max(0, slices.count - 1)) * Metrics.Space.hair
          HStack(spacing: Metrics.Space.hair) {
            ForEach(Array(slices.enumerated()), id: \.offset) { _, slice in
              RoundedRectangle(cornerRadius: ChartSizes.sliceCorner, style: .continuous)
                .fill(DayColors.fill(slice.kind, context))
                .overlay {
                  if slice.kind == .other {
                    Outline(color: context.palette.cardLine.color, corner: ChartSizes.sliceCorner)
                  }
                }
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
        .frame(height: 56)
        .cutsAsSeen()
        HStack {
          Say(from, .small)
          Spacer()
          Say(to, .small)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Reading.sentence([from] + slices.map(\.label) + [to]))
    }
  }
#endif
