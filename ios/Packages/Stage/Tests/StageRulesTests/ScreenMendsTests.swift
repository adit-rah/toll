import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ScreenMendsTests {
  /// Further under the last words, raising the edge left an empty strip over the button.
  @Test func theCutReachesOnlyWordsJustAboveIt() {
    let words = [Cut.Words(top: 0, height: 20, line: 20)]
    #expect(Cut.lift(edge: 10 + 12, words: words) == 12)
    #expect(Cut.lift(edge: 10 + 60, words: words) == 0)
  }

  private func choices() -> Part {
    .choices(
      id: "a", [Choice("x", Phrase("Yes")), Choice("y", Phrase("No"))], chosen: [], many: false)
  }

  @Test func answersHangAtTheBottomOverAQuietWayOut() {
    let page = Page(
      .tonight, .list, title: Phrase("Q"), parts: [choices()],
      others: [PageButton("no", Phrase("Not now"))])
    #expect(Arrangement.of(page, .lists, .large).anchored.count == 1)
  }

  @Test func theReasonAButtonIsOffSitsRightAboveIt() {
    let parts: [Part] = [.rows([Row("name", Phrase("Name"))]), .note(Phrase("Give it a name."))]
    func arranged(_ enabled: Bool) -> Arrangement {
      let page = Page(
        .tonight, .list, title: Phrase("Q"), parts: parts,
        main: PageButton("save", Phrase("Save"), .main, enabled: enabled))
      return Arrangement.of(page, .lists, .large)
    }
    #expect(arranged(false).anchored == [.part(.note(Phrase("Give it a name.")))])
    #expect(arranged(true).anchored == [])
  }

  @Test func windowsStayTwoAcrossWithNoPrices() {
    func columns(_ count: Int, _ text: TextSize) -> Int {
      Fit.windowColumns(count: count, anyDetail: false, showing: .tiles, text)
    }
    #expect(columns(6, .large) == 2)
    #expect(columns(3, .large) == 3)
    #expect(columns(6, .accessibility5) == 1)
  }

  /// No pale slab: what can't be tapped yet is an outline with words that can be read.
  @Test func aButtonThatIsNotReadyIsAnOutline() {
    #expect(ButtonLook(.main, enabled: true, fills: true) == ButtonLook(.filled, .onFill))
    #expect(ButtonLook(.main, enabled: false, fills: true) == ButtonLook(.outline, .second))
    #expect(ButtonLook(.outline, enabled: false, fills: true) == ButtonLook(.outline, .second))
    #expect(ButtonLook(.words, enabled: false, fills: true) == ButtonLook(.bare, .second))
    #expect(ButtonLook(.main, enabled: true, fills: false) == ButtonLook(.outline, .words))
    #expect(ButtonLook(.delete, enabled: true, fills: true) == ButtonLook(.delete, .delete))
  }

  @Test func rowsInAListThatCanBeArrangedAreAllOneHeight() {
    #expect(Fit.rowHeight(twoLines: false, arranged: true) == Metrics.Row.twoLines)
    #expect(Fit.rowHeight(twoLines: true, arranged: true) == Metrics.Row.twoLines)
    #expect(Fit.rowHeight(twoLines: false, arranged: false) == Metrics.Row.oneLine)
  }

  @Test func aValueThatIsNotThereTakesNoRoom() {
    #expect(!Fit.hasEnd(.nothing(nil)) && !Fit.hasEnd(.opens(nil)) && !Fit.hasEnd(.toggle(true)))
    #expect(Fit.hasEnd(.opens(Phrase("On"))) && Fit.hasEnd(.button(Phrase("Add"))))
  }

  @Test func theFirstScreensWordsTakeTheWholeWidth() {
    let page = Page(.tonight, .whole, title: Phrase("Q"), finePrint: Phrase("Fine"))
    #expect(Fit.lightHangsUnder(page))
    #expect(!Fit.lightHangsUnder(Page(.tonight, .whole, title: Phrase("Q"))))
    #expect(
      Fit.wordsOnSky(screen: 390, lightIsUp: true, lightAt: 0.8, lightUnder: true) == 390 - Metrics
        .margin * 2)
  }
}
