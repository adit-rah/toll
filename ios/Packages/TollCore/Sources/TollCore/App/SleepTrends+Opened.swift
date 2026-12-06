import Foundation

extension Reader {
  /// What an opened measure adds: the nights its chart spans, and its range where the nights are
  /// times or lengths.
  func opened(_ measure: SleepTrends.Measure) -> SleepTrends.Measure {
    var measure = measure
    if let from = measure.chart.from, let to = measure.chart.to {
      measure.span = Copy.Trends.span(from: from, to: to, calendar: calendar)
    }
    let values = measure.chart.values.compactMap { $0 }
    if [.asleepBy, .phoneDown, .timeAsleep].contains(measure.kind), let low = values.min(),
      let high = values.max(), high > low
    {
      func said(_ value: Double) -> String {
        Copy.Trends.value(measure.kind, value, calendar: calendar, anchor: anchor)
      }
      measure.range = Copy.Trends.range(said(low), said(high))
    }
    return measure
  }
}
