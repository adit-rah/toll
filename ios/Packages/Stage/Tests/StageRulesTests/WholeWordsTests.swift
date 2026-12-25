import Look
import Promises
import Testing

@testable import StageRules

@Suite("No word, number or time is broken")
struct WholeWordsTests {
  private let nbsp = "\u{a0}"

  @Test("A time and a phone number are held together, and other words aren't")
  func held() {
    #expect(WholeWords.held("Lock at 11:10 pm tonight") == "Lock at 11:10\(nbsp)pm tonight")
    #expect(
      WholeWords.held("This page can't call +44 (0)20 7946 0958.")
        == "This page can't call +44\(nbsp)(0)20\(nbsp)7946\(nbsp)0958.")
    #expect(
      WholeWords.held("Up near 7:00 am on 5 of 7 days") == "Up near 7:00\(nbsp)am on 5 of 7 days")
    #expect(WholeWords.held("2 amps") == "2 amps")
    #expect(WholeWords.held("") == "")
  }

  @Test("A number is measured at any size, a long word at the largest")
  func measured() {
    #expect(WholeWords.mayNotFit("Call +44 (0)20 7946 0958", .large))
    #expect(WholeWords.mayNotFit("Notifications and questions", .accessibility5))
    #expect(!WholeWords.mayNotFit("Notifications and questions", .large))
    #expect(!WholeWords.mayNotFit("at 11:10 pm", .large))
  }

  @Test("Only the largest sizes come down, to the least and no further")
  func sizes() {
    #expect(WholeWords.sizes(.xLarge) == [.xLarge])
    let steps = WholeWords.sizes(.accessibility5)
    #expect(steps.first == .accessibility5)
    #expect(steps.last == StageNumbers.leastForALongWord)
    #expect(steps == steps.sorted { $0.scale > $1.scale })
  }

  @Test("The first that fits is drawn, or the smallest")
  func first() {
    #expect(WholeWords.first(widest: [400, 320, 200], in: 327) == 1)
    #expect(WholeWords.first(widest: [400, 390], in: 327) == 1)
  }

  /// The longest words the app says, and the longest run that's held together.
  @Test(
    "Our longest words fit the narrowest iPhone's cards at the least size",
    arguments: ["Notifications", "tomorrow’s", "conditions"])
  func longestFit(_ word: String) {
    let narrowest = 375 - Metrics.margin * 2 - Metrics.Card.inside * 2
    for style in [TypeStyle.title, .heading, .button, .name] {
      #expect(
        Fit.width(of: word, size: style.size, StageNumbers.leastForALongWord) <= narrowest)
    }
  }
}
