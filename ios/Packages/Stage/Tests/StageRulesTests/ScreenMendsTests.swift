import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ScreenMendsTests {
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

  /// No pale slab: what can't be tapped yet is a quiet block with words that can be read.
  @Test func aButtonThatIsNotReadyIsAQuietBlock() {
    #expect(ButtonLook(.main, enabled: true) == ButtonLook(.filled, .onFill))
    #expect(ButtonLook(.main, enabled: false) == ButtonLook(.quiet, .second))
    #expect(ButtonLook(.quiet, enabled: false) == ButtonLook(.quiet, .second))
    #expect(ButtonLook(.words, enabled: false) == ButtonLook(.bare, .second))
    #expect(ButtonLook(.quiet, enabled: true) == ButtonLook(.quiet, .words))
    #expect(ButtonLook(.delete, enabled: true) == ButtonLook(.quiet, .delete))
  }

  @Test func rowsInAListThatCanBeArrangedAreAllOneHeight() {
    let one = Row("a", Phrase("Reminder"))
    let two = Row("b", Phrase("Reminder"), detail: Phrase("10 min before"))
    func height(_ row: Row, _ arranged: Bool) -> Double {
      RowLook(row, night: false, home: false, arranged: arranged, .large).height
    }
    #expect(height(one, true) == Metrics.Row.twoLines)
    #expect(height(two, true) == Metrics.Row.twoLines)
    #expect(height(one, false) == Metrics.Row.oneLine)
  }
}
