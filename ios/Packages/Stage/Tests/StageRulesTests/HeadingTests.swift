import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite("A heading stays with what it heads")
struct HeadingTests {
  private let choices = Part.choices(
    id: "note", [Choice("a", Phrase("A"))], chosen: [], many: false)

  @Test("After the lock an answer has an arrow, except to a question under a picture")
  func arrow() {
    #expect(LightLevel.locked.choicesOpen(chosen: [], many: false, on: .list))
    #expect(LightLevel.locked.choicesOpen(chosen: [], many: false, on: .home))
    #expect(!LightLevel.locked.choicesOpen(chosen: [], many: false, on: .view))
  }
}
