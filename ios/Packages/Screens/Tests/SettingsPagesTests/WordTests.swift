import Testing
import Words

@testable import SettingsPages

@Suite struct WordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: SettingsWords.self) == [])
    #expect(WordCheck.findings(in: ChangeWords.self) == [])
    #expect(WordCheck.findings(in: KnownWords.self) == [])
    #expect(WordCheck.findings(in: DeleteWords.self) == [])
    #expect(WordCheck.findings(in: SwitchWords.self) == [])
    #expect(WordCheck.findings(in: AboutWords.self) == [])
  }
}
