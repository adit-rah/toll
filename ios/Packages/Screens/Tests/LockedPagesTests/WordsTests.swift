import Testing
import Words

@testable import LockedPages

@Suite struct WordsTests {
  @Test func everySentenceKeepsToTheRules() {
    #expect(WordCheck.findings(in: LockedWords.self).isEmpty)
  }
}
