import Look
import Pages
import Promises
import Testing

@testable import StageRules

/// What parts leave empty, so that a page's gaps are from letter to letter.
@Suite struct EmptyTests {
  private func near(_ empty: Empty, _ above: Double, _ below: Double) -> Bool {
    abs(empty.above - above) < 0.5 && abs(empty.below - below) < 0.5
  }

  private func empty(
    _ part: Part, _ text: TextSize = .large, _ light: LightLevel = .evening,
    on layout: Page.Layout = .list
  ) -> Empty { part.empty(text, light, on: layout) }

  private let one = Row("a", word("Locked apps"))
  private let two = Row("b", word("Locks at"), detail: word("30 min before you sleep"))

  @Test func rowsLeaveTheSameWhateverIsInThem() {
    #expect(near(empty(.rows([one])), 20, 20))
    #expect(near(empty(.rows([two, one])), 20, 20))
    #expect(near(empty(.rows([one, two])), 20, 20))
    #expect(near(empty(.rows([one]), on: .home), 18, 18))
    #expect(near(empty(.rows([two, one]), .large, .locked), 22, 22))
    let many = Part.choices(id: "c", [Choice("x", word("One"))], chosen: [], many: true)
    #expect(near(empty(many), 20, 20))
  }

  @Test func aPicturesNameIsFourteenUnderItAndTheNextPictureTwentyEightUnderThat() {
    #expect(NamedPicture.overName(.small, .large) + TypeStyle.small.empty == 14)
    #expect(NamedPicture.overNext(.large) + TypeStyle.small.empty == 28)
    // The words are as far from the picture however large they are.
    let most = TextSize.accessibility5
    #expect(NamedPicture.overName(.name, most) + TypeStyle.name.empty(at: most) == 14)
  }

  @Test func theChartOfManyNightsLeavesASmallLinesRoomAtBothEnds() {
    let nights = Part.chart(
      Chart(
        .nights, marks: [], lines: [], spoken: word("28 nights"),
        series: [.init(word("Fall asleep"), value: word("11:40 pm"))]))
    #expect(near(empty(nights), TypeStyle.small.empty, TypeStyle.small.empty))
  }

  @Test func whatIsDoneStandsAsDrawnBetweenTheWordsAndTheButton() {
    #expect(near(empty(.done(word("Screen Time is on"))), 3, 3))
  }

  @Test func aLockOfItsOwnHasTheSameRoomInsideItsLinesAtBothEnds() {
    // Over the line its name is in and under its apps, and nothing at the ends of the list: the page's gaps are there.
    let lock = Row(
      "n", word("Night"), detail: word("11:10 pm to 7:00 am"), below: .apps(shown: 6))
    let look = RowLook(lock, night: false, home: false, .large)
    #expect(look.above == 32 + Metrics.outline && look.below == 32)
    #expect(empty(.rows([lock, lock])) == Empty(TypeStyle.heading.empty, 0))
    #expect(!RowLook(two, night: false, home: false, .large).isLock)
  }

  @Test func blocksLeaveNothing() {
    let answers = Part.choices(id: "c", [Choice("x", word("One"))], chosen: [], many: false)
    let quiet = PageButton("q", word("Lock now"), .quiet)
    for text in TextSize.allCases {
      #expect(empty(answers, text) == .none)
      #expect(empty(.button(quiet), text) == .none)
      #expect(empty(.pair(quiet, quiet), text) == .none)
    }
  }

  @Test func wordsLeaveWhatTheirOwnLinesDo() {
    #expect(empty(.words(word("Hello"))) == Empty(TypeStyle.lead.empty, TypeStyle.lead.empty))
    #expect(empty(.heading(word("Hello"))).above == TypeStyle.heading.empty)
  }

  /// Or the tails of a name run into the capitals of what's under it.
  @Test func theTailsOfLargeLettersCountAsInk() {
    for style in [TypeStyle.lead, .name, .title] {
      #expect(style.emptyUnder(at: .large) == style.empty(at: .large))
      #expect(style.emptyUnder(at: .accessibility5) < style.empty(at: .accessibility5))
    }
    let gap = Gap.lines.between(.name, .small, .accessibility5)
    #expect(
      gap > 16 - TypeStyle.name.empty(at: .accessibility5)
        - TypeStyle.small.empty(at: .accessibility5))
  }

  @Test func emptyGrowsWithTheWords() {
    let small = empty(.words(word("Hello")), .large)
    let large = empty(.words(word("Hello")), .accessibility5)
    #expect(abs(large.above / small.above - 53.0 / 17) < 0.001)
    for part in [Part.rows([one]), .rows([two]), .note(word("Hello"))] {
      let grown = TextSize.allCases.map { empty(part, $0).above }
      #expect(zip(grown, grown.dropFirst()).allSatisfy { $0 <= $1 })
    }
  }

  @Test func aRowIsAsTallAsItsLinesAndWhatIsAroundThem() {
    let look = RowLook(two, night: false, home: false, .large)
    #expect(look.height == Metrics.Row.twoLines)
    #expect(look.above + look.below + look.lines.height(detail: true) == look.height)
    #expect(RowLook(one, night: false, home: false, arranged: true, .large).height == 72)
  }

  @Test func whatIsLargeAtNightIsLargeForEveryRow() {
    #expect(RowLook(one, night: true, home: false, .large).lines.name == .lockedChoice)
    #expect(RowLook(two, night: true, home: true, .large).height == Metrics.Row.atNight)
    #expect(
      RowLook(Choice("x", word("One"), detail: word("Two")), many: false, night: true, .large)
        .height == Metrics.Block.atNight)
  }
}
