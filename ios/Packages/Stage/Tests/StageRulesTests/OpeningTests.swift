import Testing

@testable import StageRules

@Suite struct OpeningTests {
  @Test func aNormalOpeningSaysNothingOnTheWay() {
    let start = 500.0
    #expect(!Opening.showsWords(waited: start - start))
    #expect(!Opening.showsWords(waited: 501.4 - start))
    #expect(Opening.showsWords(waited: 501.5 - start))
  }
}
