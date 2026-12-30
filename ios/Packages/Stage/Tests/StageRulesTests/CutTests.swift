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

  /// At the standard sizes the strip over the button stays no more than about 24 points.
  @Test func theEdgeIsNeverRaisedFarEnoughToLeaveAnEmptyStrip() {
    let picture = [Cut.Span(top: 230, height: 90)]
    #expect(Cut.lift(edge: 213, words: words) == 0)
    #expect(Cut.lift(edge: 250, words: words, things: picture) == 0)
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

  /// A heading, then a wheel or a box with blank at its top, then the edge.
  @Test func atLargeTextAnEdgeThatCutsOnlyBlankRoomGoesUpIntoTheWordsAbove() {
    let words = [Cut.Words(top: 0, height: 80, line: 80)]
    let wheel = Cut.Span(top: 136, height: 136)
    #expect(Cut.lift(edge: 140, words: words, things: [wheel], large: true) == 100)
  }

  @Test func aSliverOfAButtonIsNoCutAndAThirdIs() {
    let button = [Cut.Span(top: 100, height: 90)]
    #expect(!Cut.shows(at: 110, words: [], things: button))
    #expect(Cut.shows(at: 130, words: [], things: button))
    #expect(!Cut.shows(at: 185, words: [], things: button))
    // The last button stands whole just above the edge: the edge goes up a third into it.
    #expect(Cut.lift(edge: 196, words: [], things: button, large: true) == 36)
  }

  @Test func aPictureNeedsNoMoreThanALineToShow() {
    #expect(Cut.shows(at: 40, words: [], things: [.init(top: 0, height: 300)]))
  }

  @Test func nothingIsRaisedPastTheMost() {
    #expect(Cut.lift(edge: 500, words: words, things: [], large: true) == 0)
  }

  /// Pages can't be laid out off an iPhone, so the rule is tried on stacks like theirs: words,
  /// buttons, wheels and empty room, with the edge at every point. Wherever it moves or rests, it
  /// cuts something, unless nothing was within reach.
  @Test func atLargeTextTheEdgeAlwaysCutsSomething() {
    let kinds: [(height: Double, isWords: Bool)] = [
      (70, true), (210, true), (90, false), (136, false),
    ]
    for gap in [0.0, 8, 16, 28, 48, 80] {
      for first in kinds {
        for second in kinds {
          var words: [Cut.Words] = []
          var things: [Cut.Span] = []
          var top = 0.0
          for part in [first, second, first] {
            if part.isWords {
              words.append(.init(top: top, height: part.height, line: 70))
            } else {
              things.append(.init(top: top, height: part.height))
            }
            top += part.height + gap
          }
          for edge in stride(from: 60.0, to: top, by: 1) {
            let cut = edge - Cut.lift(edge: edge, words: words, things: things, large: true)
            #expect(
              Cut.shows(at: cut, words: words, things: things), "\(gap) \(first) \(second) \(edge)")
          }
        }
      }
    }
  }
}
