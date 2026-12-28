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
    #expect(
      chart.lines.map { $0.label.text.replacingOccurrences(of: "\u{a0}", with: " ") } == [
        "11:50 pm", "7:00 am",
      ])
  }
}
