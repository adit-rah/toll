import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite("A heading stays with what it heads")
struct HeadingTests {
  private let choices = Part.choices(
    id: "note", [Choice("a", Phrase("A"))], chosen: [], many: false)

  @Test("A heading over the answers moves down with them, and the page's title stays")
  func movesDown() {
    let page = Page(
      PageID("more"), .list, wayOut: .close, title: Phrase("More for Sam"),
      parts: [.words(Phrase("Words")), .heading(Phrase("Send a note")), choices])
    for light in [LightLevel.evening, .locked] {
      let arranged = Arrangement.of(page, light, .large)
      #expect(arranged.top.map(\.kind) == [.text])
      #expect(arranged.anchored.map(\.kind) == [.heading, .choices])
    }
  }

  @Test("After the lock an answer has an arrow, except to a question under a picture")
  func arrow() {
    #expect(LightLevel.locked.choicesOpen(chosen: [], many: false, on: .list))
    #expect(LightLevel.locked.choicesOpen(chosen: [], many: false, on: .home))
    #expect(!LightLevel.locked.choicesOpen(chosen: [], many: false, on: .view))
  }
}
