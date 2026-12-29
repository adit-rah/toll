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

  /// Where something is cut already, the strip over the button stays no more than about 24 points.
  @Test func anEdgeThatCutsSomethingIsNeverRaisedFar() {
    let card = [Cut.Span(top: 90, height: 200)]
    #expect(Cut.lift(edge: 213, words: words, things: card) == 0)
    #expect(Cut.lift(edge: 250, words: words, things: card) == 0)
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

  /// A page that goes on has to look like it, however far up the last thing ends.
  @Test func anEdgeInAGapIsRaisedIntoTheLastLine() {
    let words = [Cut.Words(top: 100, height: 120, line: 40)]
    #expect(Cut.lift(edge: 260, words: words, things: []) == 60)
    #expect(Cut.lift(edge: 230, words: words, things: [.init(top: 100, height: 120)]) == 30)
  }

  @Test func anEdgeInAGapUnderAPictureCutsThePicture() {
    let words = [Cut.Words(top: 0, height: 40, line: 40)]
    let picture = Cut.Span(top: 60, height: 140)
    #expect(Cut.lift(edge: 232, words: words, things: [picture]) == 56)
  }

  @Test func anEdgeThatAlreadyCutsSomethingStaysPut() {
    let words = [Cut.Words(top: 0, height: 40, line: 40)]
    let button = Cut.Span(top: 80, height: 100)
    #expect(Cut.lift(edge: 140, words: words, things: [button]) == 0)
  }

  @Test func aGapTooWideIsLeftAlone() {
    #expect(Cut.lift(edge: 400, words: words, things: []) == 0)
  }

  @Test func wordsAtTheBottomAreCutThroughTheirMiddle() {
    let words = [Cut.Words(top: 0, height: 80, line: 80)]
    let heading = Cut.Span(top: 0, height: 80)
    #expect(Cut.lift(edge: 120, words: words, things: [heading]) == 80)
  }
}
