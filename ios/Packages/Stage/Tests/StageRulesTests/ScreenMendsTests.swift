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
    #expect(Arrangement.of(page, .evening, .large).anchored.count == 1)
  }

  @Test func theReasonAButtonIsOffSitsRightAboveIt() {
    let parts: [Part] = [.rows([Row("name", Phrase("Name"))]), .note(Phrase("Give it a name."))]
    func arranged(_ enabled: Bool) -> Arrangement {
      let page = Page(
        .tonight, .list, title: Phrase("Q"), parts: parts,
        main: PageButton("save", Phrase("Save"), .main, enabled: enabled))
      return Arrangement.of(page, .evening, .large)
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
    #expect(ButtonLook(.main, enabled: true) == ButtonLook(.filled, .onFill))
    #expect(ButtonLook(.main, enabled: false) == ButtonLook(.quiet, .second))
    #expect(ButtonLook(.quiet, enabled: false) == ButtonLook(.quiet, .second))
    #expect(ButtonLook(.words, enabled: false) == ButtonLook(.bare, .second))
    #expect(ButtonLook(.quiet, enabled: true) == ButtonLook(.quiet, .words))
    #expect(ButtonLook(.delete, enabled: true) == ButtonLook(.delete, .delete))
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
}
