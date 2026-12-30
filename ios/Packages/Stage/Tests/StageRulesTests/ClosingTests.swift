import Look
import Promises
import Testing

@testable import StageRules

@Suite("A page that's a little too tall")
struct ClosingTests {
  /// "What keeps you up?" on the smallest iPhone, as drawn there: the room under the way out, and
  /// everything in it down to the foot of the second button.
  let room = Phone.se.room
  let keeps = Closing.Drawn(
    beforeButtons: Metrics.Gap.wordsToWhatTheyIntroduce + Closing.Drawn.overButtons,
    buttonsApart: 1, underTitle: Metrics.Gap.aThingAndItsWords,
    beforeParts: Metrics.Gap.wordsToWhatTheyIntroduce,
    wordsSpare: Metrics.Button.height - Metrics.tap,
    bottomMargin: StageNumbers.bottomWithoutBar)
  /// Two lines over six answers, and two buttons.
  var height: Double {
    TypeStyle.title.lineHeight + TypeStyle.lead.lineHeight + 8 * Metrics.Button.height
      + 5 * Metrics.Gap.choices + Metrics.Gap.stackedButtons + keeps.beforeButtons
      + Metrics.Gap.aThingAndItsWords + Metrics.Gap.wordsToWhatTheyIntroduce
  }
  /// Everything it can give before its margin does, and then with the margin and the last of the
  /// room over the buttons.
  var beforeMargin: Closing {
    Closing(
      beforeButtons: keeps.beforeButtons - StageNumbers.leastOverButtons,
      betweenButtons: Metrics.Gap.stackedButtons - Closing.least,
      underTitle: Metrics.Gap.aThingAndItsWords - Closing.least,
      beforeParts: Metrics.Gap.wordsToWhatTheyIntroduce - Closing.least,
      wordsButtons: keeps.wordsSpare)
  }
  let margin = StageNumbers.bottomWithoutBar - StageNumbers.leastBottomMargin
  var most: Double {
    beforeMargin.total + margin + StageNumbers.leastOverButtons - Closing.least
  }

  @Test("The keeps page fits, with nothing under its least size")
  func keepsFits() {
    let over = height - room
    let closing = Closing.of(over: over, keeps, .large)
    #expect(closing.total == over)
    #expect(keeps.beforeButtons - closing.beforeButtons >= Closing.least)
    #expect(Metrics.Gap.stackedButtons - closing.betweenButtons >= Closing.least)
    #expect(Metrics.Button.height - closing.wordsButtons >= Metrics.tap)
    #expect(keeps.bottomMargin - closing.bottomMargin >= StageNumbers.leastBottomMargin)
  }

  @Test("Gaps go first, then the words-only button, then the margin, each only as far as needed")
  func order() {
    #expect(Closing.of(over: 20, keeps, .large) == Closing(beforeButtons: 20))
    var first = beforeMargin
    first.bottomMargin = 1
    #expect(Closing.of(over: first.total, keeps, .large) == first)
    // The last of the room over the buttons goes after everything else.
    let late = Closing.of(over: beforeMargin.total + margin + 2, keeps, .large)
    #expect(late.beforeButtons == beforeMargin.beforeButtons + 2)
  }

  @Test("Where everything together isn't enough, nothing closes")
  func allOrNothing() {
    #expect(Closing.of(over: most, keeps, .large).total == most)
    #expect(Closing.of(over: most + 1, keeps, .large) == .none)
  }

  @Test("A page that's truly long keeps its gaps and scrolls")
  func long() {
    #expect(Closing.of(over: 900, keeps, .large) == .none)
  }

  @Test("Above a home bar the margin isn't there to take")
  func homeBar() {
    var tall = keeps
    tall.bottomMargin = 0
    #expect(Closing.of(over: most - margin + 1, tall, .large) == .none)
    #expect(Closing.of(over: most - margin, tall, .large).bottomMargin == 0)
  }

  @Test("At the largest sizes of words nothing closes")
  func largestWords() {
    for text in TextSize.allCases where text.isAccessibility {
      #expect(Closing.of(over: 10, keeps, text) == .none)
    }
  }

  @Test("What's read last keeps clear of the button while anything else can give")
  func overTheButton() {
    for over in stride(from: 1.0, through: beforeMargin.total, by: 1) {
      let closing = Closing.of(over: over, keeps, .large)
      #expect(closing.total == over)
      #expect(keeps.beforeButtons - closing.beforeButtons >= StageNumbers.leastOverButtons)
    }
  }
}
