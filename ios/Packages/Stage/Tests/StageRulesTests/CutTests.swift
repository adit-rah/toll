import StageRules
import Testing

struct CutTests {
  private let words = [Cut.Words(top: 100, height: 120, line: 40)]

  @Test func anEdgeThroughALineStaysPut() {
    #expect(Cut.lift(edge: 180 + 20, words: words) == 0)
    #expect(Cut.lift(edge: 180 + 26, words: words) == 0)
  }

  @Test func anEdgeBetweenTwoLinesGoesUpToTheMiddleOfTheOneAbove() {
    #expect(Cut.lift(edge: 180, words: words) == 20)
  }

  @Test func anEdgeInTheGapUnderTheWordsGoesUpIntoTheLastLine() {
    #expect(Cut.lift(edge: 250, words: words) == 50)
  }

  @Test func wordsFarAboveTheEdgeAreLeftAlone() {
    #expect(Cut.lift(edge: 400, words: words) == 0)
  }

  @Test func wordsBesideOthersCountAsThrough() {
    let beside = words + [Cut.Words(top: 160, height: 40, line: 40)]
    #expect(Cut.lift(edge: 180, words: beside) == 0)
  }

  @Test func withNoWordsNothingMoves() {
    #expect(Cut.lift(edge: 300, words: []) == 0)
  }
}
