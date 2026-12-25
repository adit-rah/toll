import Testing
import Words

@testable import FriendsPages

@Suite struct WordTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: FriendWords.self) == [])
  }
}
