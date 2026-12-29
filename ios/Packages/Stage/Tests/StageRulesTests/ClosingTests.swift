import Look
import Promises
import Testing

@testable import StageRules

@Suite("A page that's a little too tall")
struct ClosingTests {
  /// "What keeps you up?" on the smallest iPhone, as drawn there: the room under the way out, and
  /// everything in it down to the foot of the second button.
  let room = 667.0 - 20 - StageNumbers.bottomWithoutBar - 57
  let height = 648.0
  let keeps = Closing.Drawn(
    beforeButtons: 40, buttonsApart: 1, underTitle: 12, beforeParts: 28,
    wordsSpare: Metrics.Button.height - Metrics.tap,
    bottomMargin: StageNumbers.bottomWithoutBar)

  @Test("The keeps page fits, with nothing under its least size")
  func keepsFits() {
    let over = height - room
    let closing = Closing.of(over: over, keeps, .large)
    #expect(closing.total == over)
    #expect(40 - closing.beforeButtons >= Closing.least)
    #expect(12 - closing.betweenButtons >= Closing.least)
    #expect(Metrics.Button.height - closing.wordsButtons >= Metrics.tap)
    #expect(keeps.bottomMargin - closing.bottomMargin >= StageNumbers.leastBottomMargin)
  }

  @Test("Gaps go first, then the words-only button, then the margin, each only as far as needed")
  func order() {
    #expect(Closing.of(over: 20, keeps, .large) == Closing(beforeButtons: 20))
    #expect(
      Closing.of(over: 65, keeps, .large)
        == Closing(
          beforeButtons: 24, betweenButtons: 4, underTitle: 4, beforeParts: 20, wordsButtons: 12,
          bottomMargin: 1))
    // The last of the room over the buttons goes after everything else.
    #expect(Closing.of(over: 74, keeps, .large).beforeButtons == 26)
  }

  @Test("Where everything together isn't enough, nothing closes")
  func allOrNothing() {
    #expect(Closing.of(over: 80, keeps, .large).total == 80)
    #expect(Closing.of(over: 81, keeps, .large) == .none)
  }

  @Test("A page that's truly long keeps its gaps and scrolls")
  func long() {
    #expect(Closing.of(over: 900, keeps, .large) == .none)
  }

  @Test("Above a home bar the margin isn't there to take")
  func homeBar() {
    var tall = keeps
    tall.bottomMargin = 0
    #expect(Closing.of(over: 74, tall, .large) == .none)
    #expect(Closing.of(over: 72, tall, .large).bottomMargin == 0)
  }

  @Test("At the largest sizes of words nothing closes")
  func largestWords() {
    for text in TextSize.allCases where text.isAccessibility {
      #expect(Closing.of(over: 10, keeps, text) == .none)
    }
  }

  @Test("What's read last keeps clear of the button while anything else can give")
  func overTheButton() {
    for over in stride(from: 1.0, through: 64, by: 1) {
      let closing = Closing.of(over: over, keeps, .large)
      #expect(closing.total == over && 40 - closing.beforeButtons >= 16)
    }
  }
}
