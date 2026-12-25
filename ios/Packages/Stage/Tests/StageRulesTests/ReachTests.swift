import Look
import Promises
import Testing

@testable import StageRules

@Suite("Where a thumb reaches")
struct ReachTests {
  let night = page(
    .list, wayOut: .close, parts: [choices(["It’s urgent", "5 minutes", "I can’t sleep"])],
    main: PageButton("keep", word("Keep them locked"), .main))
  let answers = ["Track", "Free", "Thinking", "Late", "Trouble", "Changes"]

  /// The words of "What keeps you up?": its title and the line under it.
  private func upTo(_ phone: Phone, words: Double, _ arranged: Arrangement) -> Double {
    phone.height - phone.top - phone.bottom - 57 - words - (arranged.answers?.toFirst ?? 0)
  }

  @Test("The first answer's middle is never over 585, and moves only where it has to")
  func lowered() {
    let question = page(
      .list, wayOut: .back, parts: [choices(answers, many: true)],
      main: PageButton("go", word("Continue"), .main))
    let titled = Page(
      question.id, .list, wayOut: .back, title: word("What keeps you up?"),
      lead: word("Choose all that apply."), parts: question.parts, main: question.main)
    let arranged = Arrangement.of(titled, .lists, .large)
    #expect(arranged.answers == Answers(start: 0, toFirst: 28 + 28))
    func moved(_ phone: Phone, spare: Double) -> Double {
      Reach.lowered(firstAnswer: upTo(phone, words: 80, arranged), spare: spare)
    }
    #expect(moved(.se, spare: 0) == 0)
    #expect(moved(.usual, spare: 98) == 0)
    let down = moved(.max, spare: 180)
    #expect(down == 82)
    #expect(upTo(.max, words: 80, arranged) - down == StageNumbers.highestAnswer)
  }

  @Test("Only room to spare is used, so nothing starts to scroll", arguments: Phone.all)
  func loweredOnlySpare(_ phone: Phone) {
    for spare in [-400.0, -1, 0, 12, 40] {
      #expect(Reach.lowered(firstAnswer: 700, spare: spare) == max(0, spare))
    }
  }

  @Test("A heading comes down with its answers, and other words stay", arguments: TextSize.allCases)
  func heading(_ text: TextSize) {
    let under = page(
      .list, wayOut: .back, parts: [.words(word("a")), .heading(word("b")), choices(answers)],
      main: lockButton)
    let found = Arrangement.of(under, .lists, text).answers
    #expect(found?.start == 1)
    let plain = page(.list, wayOut: .back, parts: [.rows([])], main: lockButton)
    #expect(Arrangement.of(plain, .lists, text).answers == nil)
  }

  @Test("After the lock the answers are low already")
  func nightAnswers() {
    #expect(Arrangement.of(night, .locked, .large).answers == nil)
  }

  @Test("A small button at the top is for a tab's own page, unless the page says it lower down too")
  func corners() {
    func with(_ tab: Page.Tab?, others: [PageButton] = []) -> Page {
      Page(
        PageID("p"), .list, wayOut: tab == nil ? .close : nil, title: word("t"),
        corner: lockButton, others: others, tab: tab)
    }
    #expect(Reach.onlyAtTheTop(with(.friends)) == [])
    #expect(Reach.onlyAtTheTop(with(nil)) == ["lock"])
    #expect(Reach.onlyAtTheTop(with(nil, others: [lockButton])) == [])
    #expect(Reach.onlyAtTheTop(night) == [])
  }
}
