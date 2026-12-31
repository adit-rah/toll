import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct MendsTests {
  @Test func aSwitchKnobHoldsItsTick() {
    // The knob is the switch's height less the space around it.
    #expect(Metrics.Switch.tick <= (Metrics.Switch.height - 2 * Metrics.Switch.aroundKnob) * 0.6)
  }
}

@Suite("Pages with a long list or several answers")
struct LongPageTests {
  @Test("The count stands off the cross as far as off the arrow, which is narrower")
  func stepAfterAMark() {
    #expect(Fit.stepPull(.close) < Fit.stepPull(.back))
  }

  @Test("At the largest sizes no answer to a question is held over the others")
  func questionButtons() {
    let page = Page(
      PageID("ask"), .view, title: Phrase("A question"),
      main: PageButton("yes", Phrase("Yes"), .main),
      others: [PageButton("no", Phrase("No"), .quiet), PageButton("not-now", Phrase("Not now"))])
    let large = Arrangement.of(page, .evening, .accessibility3)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored.suffix(3).flatMap(\.ids) == ["no", "yes", "not-now"])
    #expect(Arrangement.of(page, .evening, .large).pinned.count == 3)
  }
}
