import Testing
import Words

@testable import TrialPages

@Suite struct TrialWordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: TrialWords.self) == [])
  }
}
