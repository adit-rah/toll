import Testing
import Words

@testable import QuestionPages

@Suite struct QuestionWordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: QuestionWords.self) == [])
  }
}
