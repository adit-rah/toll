import Testing
import Words

@testable import CantSleepPages

@Suite struct WordsTests {
  @Test func everySentenceKeepsToTheRules() {
    #expect(WordCheck.findings(in: CantSleepWords.self).isEmpty)
    #expect(WordCheck.findings(in: HelpWords.self).isEmpty)
    #expect(WordCheck.findings(in: NotCalledWords.self).isEmpty)
  }
}
