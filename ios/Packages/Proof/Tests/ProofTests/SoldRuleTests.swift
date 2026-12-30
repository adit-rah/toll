import Foundation
import Pages
import Promises
import Testing

@testable import Proof

struct SoldRuleTests {
  private func page(_ parts: [Part], title: Phrase = Phrase("Windows")) -> Page {
    Page(.tonight, .list, title: title, parts: parts)
  }

  @Test func aPageWithAPriceSaysNothingOfLocking() {
    #expect(soldWords(page([.words(Phrase("$1.99")), .note(Phrase("Apps locked"))])) != [])
    #expect(soldWords(page([.note(Phrase("Apps locked"))])) == [])
    #expect(soldWords(page([.words(Phrase("$1.99")), .note(Phrase("By the clock"))])) == [])
  }

  @Test func soDoesOneThatOnlyNamesAWindowForSale() {
    let lake = WindowChoice(WindowID(rawValue: "lake"), Phrase("Mountain lake"))
    let shelf = Part.windows(id: "w", [lake], chosen: nil)
    #expect(soldWords(page([shelf, .words(Phrase("Nothing is blocked"))])) != [])
    #expect(soldWords(page([shelf], title: Phrase("Unlock a view"))) != [])
  }

  @Test func theWordsForLargeTextAreReadToo() {
    let phrase = Phrase("A view", large: "Unlock")
    #expect(soldWords(page([.words(Phrase("Buy")), .words(phrase)])) == ["Unlock"])
  }
}
