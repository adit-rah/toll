import Testing
import Words

@testable import PlanPages

@Suite struct PlanWordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: PlanPageWords.self) == [])
  }
}
