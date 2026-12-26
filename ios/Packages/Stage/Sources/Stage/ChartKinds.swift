#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  extension ChartView {
    /// Upright bars from nothing. One with a value written over it stands out.
    var bars: some View {
      let most = Double(max(1, chart.marks.compactMap(\.from).max() ?? 1))
      return HStack(alignment: .bottom, spacing: 6) {
        ForEach(Array(chart.marks.enumerated()), id: \.offset) { _, mark in
          let strong = mark.value != nil
          VStack(spacing: 4) {
            if let value = mark.value {
              Say(value, .small).lineLimit(1).minimumScaleFactor(0.5)
            }
            RoundedRectangle(cornerRadius: 4)
              .fill(strong ? Colors.dataFirst.color : context.palette.secondButtonLine.color)
              .frame(height: max(4, 100 * Double(mark.from ?? 0) / most))
            if let label = mark.label {
              Say(label, strong ? .name : .small).lineLimit(1).minimumScaleFactor(0.5)
            }
          }
          .frame(maxWidth: .infinity)
        }
      }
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
