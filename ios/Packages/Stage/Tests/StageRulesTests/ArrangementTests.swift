import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ArrangementTests {
  let answers = choices(["It’s urgent", "5 minutes", "I can’t sleep"])
  let keep = PageButton("keep", word("Keep them locked"), .main)

  @Test func afterTheLockWhatCanBeTappedSitsAtTheBottom() {
    let night = page(.list, parts: [.heading(word("h")), answers], main: keep)
    let arranged = Arrangement.of(night, .locked, .large)
    #expect(arranged.anchored.map(\.kind) == [.heading, .choices])
    #expect(arranged.top.isEmpty)
    #expect(arranged.pinned == [keep])
  }

  @Test func byDayAQuestionWithNoButtonHasItsAnswersAtTheBottom() {
    let bare = Arrangement.of(page(.list, parts: [answers]), .evening, .large)
    #expect(bare.anchored.count == 1)
    let withButton = Arrangement.of(page(.list, parts: [answers], main: keep), .evening, .large)
    #expect(withButton.anchored.isEmpty)
    let under = Arrangement.of(page(.view, parts: [answers]), .evening, .large)
    #expect(under.anchored.isEmpty)
  }

  /// Rows that lead somewhere are a list to read, not answers to a question.
  @Test func byDayAListOfPlacesToGoStaysAtTheTop() {
    let links = Part.rows([Row("running", word("Coffee and lights"), end: .opens(nil))])
    let list = Arrangement.of(page(.list, parts: [links]), .evening, .large)
    #expect(list.anchored.isEmpty)
    #expect(list.top.count == 1)
  }

  @Test func byDayASwitchStaysUnderTheWordsItBelongsTo() {
    let asks = Part.rows([Row("ask", word("Ask if free time was well spent"), end: .toggle(true))])
    let list = Arrangement.of(
      page(.list, parts: [.note(word("At most one a day.")), asks]), .evening, .large)
    #expect(list.anchored.isEmpty && list.top.count == 2)
  }

  /// A headline that fills a small iPhone would carry the button off with it.
  @Test func homeCanKeepItsButtonWhereItIsAtTheLargestText() {
    let rows = Part.rows([Row("alarm", word("Alarm"))])
    let skipped = Page(
      .tonight, .home, parts: [rows], main: lockButton, tab: .tonight, pinsMain: true)
    #expect(Arrangement.of(skipped, .evening, .accessibility5).pinned == [lockButton])
  }

  @Test func homeHangsFromTheTabs() {
    let time = Part.bigTime(
      above: word("Apps lock at"), value: word("11:10 pm"), below: nil, locked: false, opens: nil)
    let home = page(
      .home, parts: [time, .heading(word("Coming up")), .rows([])], main: lockButton, tab: .tonight)
    let usual = Arrangement.of(home, .evening, .large)
    #expect(usual.top.count == 1)
    #expect(usual.anchored.map(\.kind) == [.heading, .list])
    #expect(usual.pinned == [lockButton])
    let large = Arrangement.of(home, .evening, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored.first == .buttons([lockButton]))
  }

  @Test func atTheLargestSizesOffersWithNoMainButtonKeepTheirOrder() {
    let offers = [
      PageButton("first", word("What to do"), .quiet),
      PageButton("second", word("Play"), .quiet),
    ]
    let large = Arrangement.of(page(.view, others: offers), .awake, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored == [.buttons(offers)])
  }

  @Test func atTheLargestSizesOnlyOneButtonStaysPinned() {
    let others = [PageButton("a", word("Change the times"), .quiet)]
    let two = page(.list, main: keep, others: others)
    #expect(Arrangement.of(two, .evening, .large).pinned.count == 2)
    let large = Arrangement.of(two, .evening, .accessibility5)
    #expect(large.pinned == [keep])
    #expect(large.anchored == [.buttons(others)])
  }

  @Test func equalAnswersStandBesideEachOtherWhileTheyFit() {
    let ask = page(
      .view, main: PageButton("well", word("Well"), .main),
      others: [PageButton("badly", word("Badly"), .main), PageButton("skip", word("Skip"))])
    #expect(Arrangement.of(ask, .day, .large).sideBySide)
    #expect(!Arrangement.of(ask, .day, .accessibility5).sideBySide)
    #expect(!Arrangement.of(page(.list, main: keep), .evening, .large).sideBySide)
  }

  @Test func buttonsAfterACardBelongInsideIt() {
    let card = Card(title: word("A full week"))
    let ok = PageButton("ok", word("OK"), .quiet)
    let blocks = Arrangement.joined([.card(card), .button(ok), .words(word("x")), .button(ok)])
    #expect(blocks == [.card(card, [ok]), .part(.words(word("x"))), .part(.button(ok))])
  }

  @Test func aCardOfOneLineThatOpensIsSmall() {
    #expect(Card(title: word("Your weekly review is ready"), opens: "review").isOneLine)
    #expect(!Card(title: word("Tomorrow"), detail: word("Email"), opens: "t").isOneLine)
    #expect(Card(title: word("Tomorrow"), detail: word("Email"), opens: "t").showsArrow)
    #expect(!Card(title: word("Tomorrow")).showsArrow)
  }

  @Test func choicesGetAnArrowOnlyWhenTheyActAtOnce() {
    #expect(LightLevel.locked.choicesOpen(chosen: [], many: false))
    #expect(!LightLevel.locked.choicesOpen(chosen: ["a"], many: false))
    #expect(!LightLevel.locked.choicesOpen(chosen: [], many: true))
    #expect(!LightLevel.evening.choicesOpen(chosen: [], many: false))
  }

  @Test func theSpaceBetweenBlocks() {
    #expect(BlockKind.gap(.title, .text) < BlockKind.gap(.title, .list))
    #expect(BlockKind.gap(.title, .list) < BlockKind.gap(.title, .heading))
    #expect(BlockKind.gap(.choices, .choices) < BlockKind.gap(.list, .list))
    for above in [BlockKind.card, .chart, .list] {
      #expect(BlockKind.gap(above, .heading) == Metrics.Gap.betweenGroups)
      #expect(BlockKind.gap(.heading, above) < BlockKind.gap(above, .heading))
    }
    for kind in BlockKind.allCases {
      #expect(BlockKind.gap(kind, .heading) >= Metrics.Space.close)
    }
  }
}
