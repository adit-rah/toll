#if canImport(SwiftUI)
  import Look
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
        let centers = BarValues.centers(widths, across: space.size.width, gap: 6)
        let step = (space.size.width + 6) / Double(max(1, chart.marks.count))
        HStack(alignment: .bottom, spacing: 6) {
          ForEach(Array(chart.marks.enumerated()), id: \.offset) { index, mark in
            let over = Double(index) * step + (step - 6) / 2
            bar(mark, most: most, shift: centers[index].map { $0 - over })
          }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
      }
      .frame(height: Self.tallestBar + 2 * valueHeight + 8)
      .cutsAsSeen()
    }

    private static var tallestBar: Double { 146 }

    /// `shift` moves its number from over its middle. Nil draws no number.
    private func bar(_ mark: Chart.Mark, most: Double, shift: Double?) -> some View {
      let strong = mark.value != nil
      let height = max(4, Self.tallestBar * Double(mark.from ?? 0) / most)
      return VStack(spacing: 4) {
        Color.clear.frame(height: valueHeight)
          .overlay(alignment: .bottom) {
            if let value = mark.value, let shift {
              Say(value, .name).lineLimit(1).fixedSize().offset(x: shift)
            }
          }
        RoundedRectangle(cornerRadius: 4)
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
      HStack(spacing: 16) {
        ForEach(Array(chart.series.enumerated()), id: \.offset) { index, series in
          HStack(spacing: 6) {
            swatch(second: index > 0).frame(width: 12, height: 12)
            Say(series.name, .small)
          }
        }
      }
    }

    private func swatch(second: Bool) -> some View {
      let color = (second ? Colors.dataSecond : Colors.dataFirst).color
      return Group {
        if second {
          RoundedRectangle(cornerRadius: 2).fill(color)
        } else {
          Circle().fill(color)
        }
      }
    }

    /// Two groups side by side, each with a line at its average and its value under it.
    var compared: some View {
      VStack(spacing: 8) {
        HStack(spacing: 0) {
          lineLabels(.leading).frame(width: side)
          Canvas { canvas, size in
            for line in chart.lines {
              canvas.fill(
                Path(CGRect(x: 0, y: share(line.at) * size.height, width: size.width, height: 1)),
                with: .color(context.palette.rowLine.color))
            }
            let half = size.width / 2
            for (side, series) in chart.series.prefix(2).enumerated() {
              let marks = chart.marks.filter { $0.second == (side == 1) }
              let step = (half - 24) / Double(max(1, marks.count - 1))
              for (index, mark) in marks.enumerated() {
                guard let from = mark.from else { continue }
                let box = CGRect(
                  x: half * Double(side) + 12 + step * Double(index) - 5,
                  y: share(from) * size.height - 5, width: 10, height: 10)
                let shape =
                  side == 1 ? Path(roundedRect: box, cornerRadius: 2) : Path(ellipseIn: box)
                let color = side == 1 ? Colors.dataSecond : Colors.dataFirst
                canvas.fill(shape, with: .color(color.color))
              }
              if let average = series.average {
                let y = share(average) * size.height - 1
                canvas.fill(
                  Path(CGRect(x: half * Double(side) + 4, y: y, width: half - 8, height: 2)),
                  with: .color(context.ink))
              }
            }
          }
        }
        .frame(height: 140)
        .cutsAsSeen()
        HStack(alignment: .top, spacing: 8) {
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
