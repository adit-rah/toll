import Testing
import Words

@testable import HomePages

@Suite struct WordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: TonightWords.self) == [])
  }
}
