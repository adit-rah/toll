import SwiftUI
import TollCore
import TollUI

/// A measure's last two weeks, one column a night, oldest at the left: a dot for a time (earlier
/// higher, as a day reads down) or a bar for an amount. Quiet guide hairlines, a smooth connecting
/// line for times on neighbouring nights, vertical gradient bars for amounts, a fine dashed baseline for the first nights,
/// and a subtle tinted recent-week reference so trends read at a glance without stark rules.
struct TrendChart: View {
  let chart: SleepTrends.Chart
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight

  var body: some View {
    Canvas { context, size in
      let values = chart.values
      guard !values.isEmpty else { return }
      let scale = Scale(chart: chart, height: size.height)
      let step = size.width / CGFloat(values.count)
      let recentFrom = values.count - chart.recentColumns

      // Quiet horizontal guide hairlines for spatial grounding.
      for frac in [0.15, 0.5, 0.85] as [CGFloat] {
        let y = size.height * frac
        var guide = Path()
        guide.move(to: CGPoint(x: 0, y: y))
        guide.addLine(to: CGPoint(x: size.width, y: y))
        context.stroke(
          guide, with: .color(TollColor.separator.opacity(isNight ? 0.35 : 0.48)),
          lineWidth: 0.5)
      }

      if let first = chart.first {
        band(first, in: context, from: 0, to: size.width, scale: scale, dashed: true)
      }
      if let recent = chart.recent {
        band(
          recent, in: context, from: step * CGFloat(recentFrom), to: size.width, scale: scale,
          dashed: false)
      }

      switch chart.style {
      case .times:
        drawTimes(values, recentFrom: recentFrom, step: step, scale: scale, in: &context)
      case .bars:
        drawBars(
          values, recentFrom: recentFrom, step: step, scale: scale, height: size.height,
          in: &context)
      }
    }
    .accessibilityHidden(true)
  }

  private func drawTimes(
    _ values: [Double?], recentFrom: Int, step: CGFloat, scale: Scale,
    in context: inout GraphicsContext
  ) {
    let points: [(column: Int, point: CGPoint)] = values.enumerated().compactMap { col, value in
      guard let value else { return nil }
      return (col, CGPoint(x: step * (CGFloat(col) + 0.5), y: scale.y(value)))
    }
    // Only neighbouring nights are joined: a line across a night without a value would claim one.
    for pair in zip(points, points.dropFirst()) where pair.1.column == pair.0.column + 1 {
      var seg = Path()
      seg.move(to: pair.0.point)
      let midX = (pair.0.point.x + pair.1.point.x) * 0.5
      seg.addCurve(
        to: pair.1.point,
        control1: CGPoint(x: midX, y: pair.0.point.y),
        control2: CGPoint(x: midX, y: pair.1.point.y))
      let isRecent = pair.1.column >= recentFrom
      context.stroke(
        seg,
        with: .color(
          isRecent ? TollColor.accent.opacity(0.65) : TollColor.label3.opacity(0.40)),
        style: StrokeStyle(lineWidth: isRecent ? 1.5 : 1.1, lineCap: .round))
    }
    let showHalo = !isNight && scheme == .dark
    for item in points {
      let recent = item.column >= recentFrom
      let r: CGFloat = recent ? 3.5 : 2.75
      let p = item.point
      if recent && showHalo {
        context.fill(
          Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)),
          with: .radialGradient(
            Gradient(colors: [TollColor.accent.opacity(0.32), .clear]),
            center: p, startRadius: 1, endRadius: 8))
      }
      context.fill(
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
        with: .color(recent ? TollColor.accent : TollColor.label3.opacity(0.8)))
      if recent {
        context.fill(
          Path(ellipseIn: CGRect(x: p.x - 1.4, y: p.y - 1.4, width: 2.8, height: 2.8)),
          with: .color(TollColor.onAccent.opacity(scheme == .dark ? 0.25 : 0.45)))
      }
    }
  }

  private func drawBars(
    _ values: [Double?], recentFrom: Int, step: CGFloat, scale: Scale, height: CGFloat,
    in context: inout GraphicsContext
  ) {
    for (column, value) in values.enumerated() {
      guard let value else { continue }
      let x = step * (CGFloat(column) + 0.5)
      let recent = column >= recentFrom
      let top = scale.y(value)
      let width = min(12, step * 0.6)
      let rect = CGRect(
        x: x - width / 2, y: top, width: width, height: max(3, height - top))
      let path = Path(roundedRect: rect, cornerRadius: min(3.5, width / 2))
      if recent {
        context.fill(
          path,
          with: .linearGradient(
            Gradient(colors: [TollColor.accent, TollColor.accent.opacity(0.55)]),
            startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: height)))
      } else {
        context.fill(
          path,
          with: .linearGradient(
            Gradient(colors: [TollColor.bar, TollColor.bar.opacity(0.55)]),
            startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: height)))
      }
    }
  }

  /// A level as a refined reference line, or a range as a soft ribbon edged by fine lines.
  private func band(
    _ band: SleepTrends.Band, in context: GraphicsContext, from x0: CGFloat, to x1: CGFloat,
    scale: Scale, dashed: Bool
  ) {
    let ys = [scale.y(band.low), scale.y(band.high)]
    if band.high > band.low, !dashed, let top = ys.min(), let bottom = ys.max() {
      context.fill(
        Path(CGRect(x: x0, y: top, width: x1 - x0, height: bottom - top)),
        with: .color(TollColor.accent.opacity(0.10)))
    }
    let colour = dashed ? TollColor.label3.opacity(0.75) : TollColor.accent.opacity(0.82)
    for y in Set(ys) {
      var line = Path()
      line.move(to: CGPoint(x: x0, y: y))
      line.addLine(to: CGPoint(x: x1, y: y))
      context.stroke(
        line, with: .color(colour),
        style: StrokeStyle(
          lineWidth: dashed ? 1.15 : 1.4, lineCap: .round, dash: dashed ? [4, 3] : []))
    }
  }

  private struct Scale {
    let low: Double
    let high: Double
    let height: CGFloat
    let times: Bool

    init(chart: SleepTrends.Chart, height: CGFloat) {
      let bands = [chart.first, chart.recent].compactMap { $0 }
      let all = chart.values.compactMap { $0 } + bands.flatMap { [$0.low, $0.high] }
      times = chart.style == .times
      var low = times ? all.min() ?? 0 : 0
      var high = all.max() ?? 1
      if high - low < (times ? 30 : 1) {
        let mid = (high + low) / 2
        low = times ? mid - 15 : 0
        high = times ? mid + 15 : max(1, high)
      }
      self.low = low
      self.high = high
      self.height = height
    }

    func y(_ value: Double) -> CGFloat {
      let inset: CGFloat = 5
      let fraction = CGFloat((value - low) / (high - low))
      let span = height - inset * 2
      return times ? inset + fraction * span : inset + (1 - fraction) * span
    }
  }
}
