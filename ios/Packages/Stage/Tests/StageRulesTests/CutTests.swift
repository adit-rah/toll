import StageRules
import Testing

struct CutTests {
  private let words = [Cut.Words(top: 100, height: 120, line: 40)]

  @Test func anEdgeThroughALineStaysPut() {
    #expect(Cut.lift(edge: 180 + 20, words: words) == 0)
    #expect(Cut.lift(edge: 180 + 26, words: words) == 0)
  }

  @Test func anEdgeBetweenTwoLinesGoesUpToTheMiddleOfTheOneAbove() {
    #expect(Cut.lift(edge: 170, words: words) == 10)
  }

  @Test func anEdgeInTheGapUnderTheWordsGoesUpIntoTheLastLine() {
    #expect(Cut.lift(edge: 212, words: words) == 12)
  }

  /// The strip over the button is the lift and the usual room: never more than about 24 points.
  @Test func theEdgeIsNeverRaisedFarEnoughToLeaveAnEmptyStrip() {
    #expect(Cut.lift(edge: 213, words: words) == 0)
    #expect(Cut.lift(edge: 250, words: words) == 0)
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
