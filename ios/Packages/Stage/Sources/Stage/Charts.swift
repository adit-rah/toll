#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// Later is lower for dots, and further right for nights.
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
      // Nights run from margin to margin: no line has a name at either side.
      let room = chart.kind == .nights ? 0 : max(10, (high - low) * 0.08)
      return (low - room)...(high + room)
    }

    func share(_ value: Int) -> Double {
      (Double(value) - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    var body: some View {
      VStack(alignment: .leading, spacing: 8) {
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

    private var dots: some View {
      VStack(spacing: 8) {
        HStack(spacing: 0) {
          lineLabels().frame(width: side)
          Canvas { canvas, size in
            if let band = chart.band {
              let top = share(band.lowerBound) * size.height
              let box = CGRect(
                x: 0, y: top, width: size.width,
                height: share(band.upperBound) * size.height - top)
              canvas.fill(
                Path(roundedRect: box, cornerRadius: 6),
                with: .color(context.palette.rowLine.color))
            }
            for line in chart.lines {
              let y = share(line.at) * size.height
              canvas.fill(
                Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                with: .color(context.palette.rowLine.color))
            }
            for (index, mark) in chart.marks.enumerated() {
              guard let from = mark.from else { continue }
              let box = CGRect(
                x: x(index, in: size.width) - 6, y: share(from) * size.height - 6, width: 12,
                height: 12)
              let shape =
                mark.second ? Path(roundedRect: box, cornerRadius: 2) : Path(ellipseIn: box)
              let color = mark.second ? Colors.dataSecond : Colors.dataFirst
              canvas.fill(shape, with: .color(color.color))
            }
          }
        }
        .frame(height: 140)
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

    /// The first and last dots are 20 in from each end.
    private func x(_ index: Int, in width: Double) -> Double {
      let count = chart.marks.count
      guard count > 1 else { return width / 2 }
      return 20 + (width - 40) * Double(index) / Double(count - 1)
    }

    private var nights: some View {
      VStack(spacing: 8) {
        Canvas { canvas, size in
          let row = size.height / Double(max(1, chart.marks.count))
          for (index, mark) in chart.marks.enumerated() {
            guard let from = mark.from, let to = mark.to else { continue }
            let box = CGRect(
              x: share(from) * size.width, y: Double(index) * row + row * 0.25,
              width: (share(to) - share(from)) * size.width, height: max(2, row * 0.5))
            let color = mark.second ? Colors.dataSecond : Colors.dataFirst
            canvas.fill(
              Path(roundedRect: box, cornerRadius: mark.second ? 0 : box.height / 2),
              with: .color(color.color))
          }
          for line in chart.lines {
            canvas.fill(
              Path(CGRect(x: share(line.at) * size.width - 1, y: 0, width: 2, height: size.height)),
              with: .color(context.ink))
          }
        }
        .frame(height: 140)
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
      RoundedRectangle(cornerRadius: 3).fill(DayColors.fill(kind, context))
        .overlay {
          if kind == .other { Outline(color: context.ink, corner: 3) }
        }
        .frame(width: 12, height: 12)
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
      VStack(spacing: 8) {
        GeometryReader { space in
          let room = space.size.width - Double(max(0, slices.count - 1)) * 2
          HStack(spacing: 2) {
            ForEach(Array(slices.enumerated()), id: \.offset) { _, slice in
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(DayColors.fill(slice.kind, context))
                .overlay {
                  if slice.kind == .other {
                    Outline(color: context.palette.cardLine.color, corner: 8)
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
