import Promises
import Testing

@testable import PlanEngine

/// The plan's times and lengths, letter for letter.
@Suite struct SpelledTests {
  @Test func aTime() {
    let said = [0, 5, 720, 750, 1265, 1439].map { PlanWords.time(TimeOfDay(minutes: $0)) }
    #expect(said == ["midnight", "12:05 am", "noon", "12:30 pm", "9:05 pm", "11:59 pm"])
  }

  @Test func aLength() {
    let said = [0, 10, 60, 90, 120, 135].map(PlanWords.length)
    #expect(
      said == [
        "0 minutes", "10 minutes", "1 hour", "1 hour 30 minutes", "2 hours", "2 hours 15 minutes",
      ])
  }
}
