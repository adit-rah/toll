import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite("Where a thumb reaches")
struct ReachTests {
  let night = page(
    .list, wayOut: .close, parts: [choices(["It’s urgent", "5 minutes", "I can’t sleep"])],
    main: PageButton("keep", word("Keep them locked"), .main))
  let answers = ["Track", "Free", "Thinking", "Late", "Trouble", "Changes"]

  @Test("After the lock the lowest button ends well up, on phones with a home bar")
  func nightGap() {
    func gap(_ phone: Phone, _ page: Page, night: Bool = true, spare: Double? = 300) -> Double {
      Reach.nightGap(page, night: night, safeBottom: phone.bottom, spare: spare)
    }
    #expect(gap(.usual, night) == StageNumbers.nightGap)
    #expect(gap(.max, night) == StageNumbers.nightGap)
    #expect(gap(.se, night) == 0)
    #expect(gap(.usual, night, night: false) == 0)
    #expect(gap(.usual, night, spare: nil) == StageNumbers.nightGap)
    #expect(gap(.usual, page(.home, tab: .tonight)) == 0)
    #expect(gap(.usual, page(.view, wayOut: .anywhere(word("Tap anywhere"))), spare: 300) == 0)
  }

  @Test("What the page already leaves at its foot counts")
  func nightGapUnder() {
    #expect(
      Reach.nightGap(night, night: true, safeBottom: 34, spare: 300, under: 16) == StageNumbers
        .nightGap - 16)
  }

  @Test("The gap goes before anything else does", arguments: Phone.all, TextSize.allCases)
  func nightGapFirst(_ phone: Phone, _ text: TextSize) {
    for height in stride(from: 300.0, through: 1_400, by: 7) {
      let spare = phone.room - height
      let gap = Reach.nightGap(night, night: true, safeBottom: phone.bottom, spare: spare)
      #expect(gap >= 0 && gap <= StageNumbers.nightGap)
      // A page that fits still does, and one that's short of room gets all of it.
      if spare >= 0 { #expect(gap <= spare) } else { #expect(gap == 0) }
      let drawn = Closing.Drawn.of(
        night, .of(night, .locked, text), true, text, width: phone.width - 48, margin: 0)
      if Closing.of(over: -spare, drawn, text) != .none { #expect(gap == 0) }
    }
  }

  /// The words of "What keeps you up?": its title and the line under it.
  private func upTo(_ phone: Phone, words: Double, _ arranged: Arrangement) -> Double {
    phone.height - phone.top - phone.bottom - Metrics.Page.wayOut - words
      - (arranged.answers?.toFirst ?? 0)
  }

  @Test("The first answer's middle is never over 585, and moves only where it has to")
  func lowered() {
    let question = page(
      .list, wayOut: .back, parts: [choices(answers, many: true)],
      main: PageButton("go", word("Continue"), .main))
    let titled = Page(
      question.id, .list, wayOut: .back, title: word("What keeps you up?"),
      lead: word("Choose all that apply."), parts: question.parts, main: question.main)
    let arranged = Arrangement.of(titled, .evening, .large)
    #expect(
      arranged.answers
        == Answers(
          start: 0, toFirst: Metrics.Gap.wordsToWhatTheyIntroduce + Metrics.Button.height / 2))
    func moved(_ phone: Phone, spare: Double) -> Double {
      Reach.lowered(firstAnswer: upTo(phone, words: 80, arranged), spare: spare)
    }
    #expect(moved(.se, spare: 0) == 0)
    // On the usual phone it's about there by itself.
    #expect(moved(.usual, spare: 98) <= Metrics.Space.close)
    let down = moved(.max, spare: 180)
    #expect(down > 0)
    #expect(upTo(.max, words: 80, arranged) - down == StageNumbers.highestAnswer)
  }

  @Test(
    "At every size of text the first answer ends up in reach, or the page has no room left",
    arguments: Phone.all, TextSize.allCases)
  func loweredAtEverySize(_ phone: Phone, _ text: TextSize) throws {
    let question = page(
      .list, wayOut: .back, parts: [choices(answers)],
      main: PageButton("go", word("Continue"), .main))
    let arranged = Arrangement.of(question, .evening, text)
    _ = try #require(arranged.answers)
    for words in stride(from: 60.0, through: 600, by: 20) {
      let height = upTo(phone, words: words, arranged)
      for spare in stride(from: 0.0, through: 300, by: 50) {
        let down = Reach.lowered(firstAnswer: height, spare: spare)
        #expect(height - down <= StageNumbers.highestAnswer || down == spare)
        #expect(down == 0 || height - down >= StageNumbers.highestAnswer)
      }
    }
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
    let found = Arrangement.of(under, .evening, text).answers
    #expect(found?.start == 1)
    let plain = page(.list, wayOut: .back, parts: [.rows([])], main: lockButton)
    #expect(Arrangement.of(plain, .evening, text).answers == nil)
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
