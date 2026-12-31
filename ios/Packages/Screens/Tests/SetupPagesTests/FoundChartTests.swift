import Promises
import Testing

@testable import SetupPages

@Suite struct FoundChartTests {
  /// The times come with the nights they came from, from Health or from steps.
  @Test(arguments: [SleepDay.From.sleep, .steps])
  func theNightsAreDrawnOverTheTimes(_ from: SleepDay.From) async throws {
    let phone = await Phone()
    phone.sleeps(.init(23, 50), .init(7), from: from)
    phone.page = .foundTimes
    let charts = phone.drawn.parts.compactMap {
      if case .chart(let chart) = $0 { chart } else { nil }
    }
    let chart = try #require(charts.first)
    #expect(chart.kind == .nights)
    #expect(chart.marks.count == 28)
    #expect(chart.marks.allSatisfy { $0.from == 710 && $0.to == 1140 })
    // The two times are written once, at the chart's ends: not on its lines, and not under it.
    #expect(
      chart.lines.map(\.at) == [710, 1140] && chart.lines.allSatisfy { $0.label.text.isEmpty })
    let ends = chart.series.compactMap { $0.value?.text }
    #expect(
      ends.map { $0.replacingOccurrences(of: "\u{a0}", with: " ") } == ["11:50 pm", "7:00 am"])
    #expect(!phone.drawn.parts.contains { if case .steppers = $0 { true } else { false } })
  }
}
