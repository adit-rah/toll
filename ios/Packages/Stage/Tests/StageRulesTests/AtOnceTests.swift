import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct AtOnceTests {
  let page = Page(
    .tonight, .list, title: Phrase("That didn’t work"),
    parts: [.words(Phrase("Call 9-1-1.", spoken: "Call 9 1 1."))], saysItself: true)

  @Test func whatWentWrongIsSaidWithoutLookingForIt() {
    let said = Reading.atOnce(page, after: .failed(.call("911")), [.go(.tonight)])
    #expect(said == "That didn’t work, Call 9 1 1")
    #expect(Reading.atOnce(page, after: .failed(.call("911")), []) != nil)
  }

  @Test func onlyOnceAndOnlyForSuchAPage() {
    // The answer to the call says it.
    #expect(Reading.atOnce(page, after: .tap("again"), [.call("911")]) == nil)
    #expect(Reading.atOnce(page, after: .leftAlone, [.fade]) == nil)
    let usual = Page(.tonight, .list, title: Phrase("Tonight"))
    #expect(Reading.atOnce(usual, after: .tap("tonight"), [.go(.tonight)]) == nil)
  }
}
