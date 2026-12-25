import Look
import Promises
import Testing

@testable import StageRules

@Suite struct MendsTests {
  @Test(arguments: TextSize.allCases)
  func theTickStaysInsideItsBoxWithRoomAroundIt(_ text: TextSize) {
    let box = 22 * text.scale
    let room = (box - Fit.tick(in: box)) / 2
    #expect(room >= box * 0.15)
  }

  @Test func aSwitchKnobHoldsItsTick() {
    // The knob is the switch's height less the space around it.
    #expect(StageNumbers.knobTick <= (32 - 6) * 0.6)
  }

  @Test func whateverTheEdgeCutsIsUnderAFade() {
    for below in [2.0, 20, 56, 200] { #expect(Fit.fades(below: below)) }
    #expect(!Fit.fades(below: 0))
  }

  @Test(arguments: [311.0, 329, 345, 364])
  func wordsOnACardEndBeforeItsLight(_ width: Double) {
    for share in [StageNumbers.lightOnCard, Metrics.Light.centerOnTheRainyStreet] {
      let end = Metrics.widgetMargin + Fit.wordsOnCard(width: width, lightAt: share)
      #expect(end <= width * share - Metrics.Light.width / 2)
    }
  }
}

@Suite("Pages with a long list or several answers")
struct LongPageTests {
  @Test("A list too long for Tonight's kind of page starts under the land, below the words")
  func longList() {
    let usual = Metrics.Gap.wordsToWhatTheyIntroduce
    #expect(Fit.gapAboveList(content: 900, room: 700, .home, .large) > StageNumbers.groundFade)
    #expect(Fit.gapAboveList(content: 600, room: 700, .home, .large) == usual)
    #expect(Fit.gapAboveList(content: 900, room: 700, .list, .large) == usual)
    #expect(Fit.gapAboveList(content: 900, room: 700, .home, .accessibility3) == usual)
  }

  @Test("The count stands off the cross as far as off the arrow, which is narrower")
  func stepAfterAMark() {
    #expect(Fit.stepPull(.close) < Fit.stepPull(.back))
  }

  @Test("At the largest sizes no answer to a question is held over the others")
  func questionButtons() {
    let page = Page(
      PageID("ask"), .above, title: Phrase("A question"),
      main: PageButton("yes", Phrase("Yes"), .main),
      others: [PageButton("no", Phrase("No"), .outline), PageButton("not-now", Phrase("Not now"))])
    let large = Arrangement.of(page, .lists, .accessibility3)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored.last == .buttons([page.main].compactMap { $0 } + page.others))
    #expect(Arrangement.of(page, .lists, .large).pinned.count == 3)
  }
}
