import SwiftUI
import TollCore
import TollUI

/// A measure opened from its card (D130): the same value and chart, larger, with the nights it
/// spans under it, its range, which way it went, and a sentence on what it is and how the chart
/// reads. The card is the glance; this is where its chart is explained.
struct TrendDetail: View {
  let measure: SleepTrends.Measure
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    SheetPage(height: 560) {
      HStack(spacing: 12) {
        IconTile(TrendCard.symbol(measure.kind), size: .row, accent: !measure.standIn)
        SheetTitle(Copy.Trends.name(measure.kind))
      }
      Text(measure.value)
        .tollType(.stat, TollColor.label)
        .padding(.top, 14)
      Text(measure.detail)
        .tollType(.detail, TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
      TrendChart(chart: measure.chart)
        .frame(height: 132)
        .padding(.top, 20)
      if let span = measure.span {
        Text(span)
          .tollType(.detail, TollColor.label2)
          .multilineTextAlignment(.center)
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.top, 8)
      }
      VStack(alignment: .leading, spacing: 10) {
        if let change = measure.change {
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            TrendGlyph(way: change.way)
            Text(change.line)
              .tollType(.body, TollColor.label)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        ForEach([measure.range, measure.context].compactMap { $0 }, id: \.self) { line in
          Text(line)
            .tollType(.body, TollColor.label)
            .fixedSize(horizontal: false, vertical: true)
        }
        Text([measure.about, measure.legend].compactMap { $0 }.joined(separator: " "))
          .tollType(.detail, TollColor.label2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.top, 20)
    } actions: {
      PrimaryButton(action: { dismiss() }) { Text(Copy.Trends.done) }
    }
    .accessibilityElement(children: .contain)
  }
}
