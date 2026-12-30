#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  extension ChartView {
    /// Upright bars from nothing, all standing on one line. One with a value stands out.
    var bars: some View {
      let most = Double(max(1, chart.marks.compactMap(\.from).max() ?? 1))
      // About as wide as the number is drawn, which has to be known before it's placed.
      let widths = chart.marks.map { mark in
        mark.value.map { Double($0.text.count) * valueSize * 0.55 }
      }
      return GeometryReader { space in
        let centers = BarValues.centers(
          widths, across: space.size.width, gap: ChartSizes.betweenBars)
        let step = (space.size.width + ChartSizes.betweenBars) / Double(max(1, chart.marks.count))
        HStack(alignment: .bottom, spacing: ChartSizes.betweenBars) {
          ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
            let over = Double(index) * step + (step - ChartSizes.betweenBars) / 2
            bar(mark, most: most, shift: centers[index].map { $0 - over })
          }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
      }
      .frame(height: ChartSizes.tallestBar + 2 * valueHeight + Metrics.Space.tight * 2)
      .cutsAsSeen()
    }

    /// `shift` moves its number from over its middle. Nil draws no number.
    private func bar(_ mark: Chart.Mark, most: Double, shift: Double?) -> some View {
      let strong = mark.value != nil
      let height = max(4, ChartSizes.tallestBar * Double(mark.from ?? 0) / most)
      return VStack(spacing: Metrics.Space.tight) {
        Color.clear.frame(height: valueHeight)
          .overlay(alignment: .bottom) {
            if let value = mark.value, let shift {
              Say(value, .name).lineLimit(1).fixedSize().offset(x: shift)
            }
          }
        RoundedRectangle(cornerRadius: ChartSizes.barCorner)
          .fill(strong ? Colors.dataFirst.color : context.palette.secondButtonLine.color)
          // An evening nobody wrote down is left empty.
          .opacity(mark.from == nil ? 0 : 1)
          .frame(height: height)
        if let label = mark.label {
          // Every letter is as tall as a bold one, so no bar stands higher than the rest.
          ZStack {
            Say(label, .name).hidden()
            Say(label, strong ? .name : .small)
          }
          .lineLimit(1).minimumScaleFactor(0.5)
        }
      }
      .frame(maxWidth: .infinity)
    }

    /// What the circles and the squares stand for.
    var legend: some View {
      HStack(spacing: Metrics.Space.medium) {
        ForEach(Array(chart.series.enumerated()), id: \.offset) { index, series in
          HStack(spacing: Metrics.Space.snug) {
            swatch(second: index > 0).frame(width: ChartSizes.mark, height: ChartSizes.mark)
            Say(series.name, .small)
          }
        }
      }
    }

    func swatch(second: Bool) -> some View {
      let color = (second ? Colors.dataSecond : Colors.dataFirst).color
      return Group {
        if second {
          RoundedRectangle(cornerRadius: ChartSizes.squareCorner).fill(color)
        } else {
          Circle().fill(color)
        }
      }
    }

    /// Two groups side by side, each with a line at its average and its value under it.
    var compared: some View {
      VStack(spacing: Metrics.Space.close) {
        HStack(spacing: 0) {
          lineLabels(.leading).frame(width: side)
          GeometryReader { space in
            let half = space.size.width / 2
            lines(space.size)
            ForEach(Array(chart.series.prefix(2).enumerated()), id: \.offset) { side, series in
              let marks = chart.marks.filter { $0.second == (side == 1) }
              let step = (half - 24) / Double(max(1, marks.count - 1))
              ForEach(Array(marks.enumerated()), id: \.offset) { index, mark in
                if let from = mark.from {
                  swatch(second: side == 1).frame(width: 10, height: 10)
                    .position(
                      x: half * Double(side) + 12 + step * Double(index),
                      y: share(from) * space.size.height)
                }
              }
              if let average = series.average {
                context.ink.frame(width: max(0, half - 8), height: 2)
                  .offset(x: half * Double(side) + 4, y: share(average) * space.size.height - 1)
              }
            }
          }
        }
        .frame(height: ChartSizes.tall)
        .cutsAsSeen()
        HStack(alignment: .top, spacing: Metrics.Space.close) {
          ForEach(Array(chart.series.prefix(2).enumerated()), id: \.offset) { _, series in
            VStack(spacing: 0) {
              Say(series.name, .small)
              if let value = series.value { Say(value, .name) }
            }
            .frame(maxWidth: .infinity)
          }
        }
        .padding(.leading, side)
      }
    }
  }
#endif
