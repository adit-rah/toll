import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ArrangementTests {
  let answers = choices(["It’s urgent", "5 minutes", "I can’t sleep"])
  let keep = PageButton("keep", word("Keep them locked"), .main)

  /// The land holds all of a question, so the view is as high as its words leave.
  @Test(arguments: [LightLevel.evening, .day, .locked, .awake])
  func everyWordOfAPageWithAViewHangsFromTheBottom(_ light: LightLevel) {
    let ask = Page(
      PageID("p"), .view, title: word("t"), lead: word("l"), parts: [.heading(word("h")), answers],
      main: keep)
    let arranged = Arrangement.of(ask, light, .large)
    #expect(arranged.top.isEmpty)
    #expect(arranged.anchored.map(\.kind) == [.title, .lead, .heading, .answers])
    #expect(arranged.pinned == [.part(.button(keep))])
  }

  /// By day and after the lock, so nothing moves on it when apps lock.
  @Test(arguments: [LightLevel.evening, .locked])
  func aPageForReadingBeginsAtTheTop(_ light: LightLevel) {
    let links = Part.rows([Row("running", word("Coffee and lights"), end: .opens(nil))])
    for parts in [[answers], [links], [.note(word("n")), links]] as [[Part]] {
      let arranged = Arrangement.of(page(.list, parts: parts), light, .large)
      #expect(arranged.anchored.isEmpty && arranged.top.count == parts.count)
    }
  }

  /// A headline that fills a small iPhone would carry the button off with it.
  @Test func homeCanKeepItsButtonWhereItIsAtTheLargestText() {
    let rows = Part.rows([Row("alarm", word("Alarm"))])
    let skipped = Page(
      .tonight, .home, parts: [rows], main: lockButton, tab: .tonight, pinsMain: true)
    #expect(
      Arrangement.of(skipped, .evening, .accessibility5).pinned == [.part(.button(lockButton))])
  }

  @Test func homeHangsFromTheTabs() {
    let time = Part.bigTime(
      above: word("Apps lock at"), value: word("11:10 pm"), below: nil, locked: false, opens: nil)
    let home = page(
      .home, parts: [time, .heading(word("Coming up")), .rows([])], main: lockButton, tab: .tonight)
    let usual = Arrangement.of(home, .evening, .large)
    #expect(usual.top.count == 1)
    #expect(usual.anchored.map(\.kind) == [.heading, .list])
    #expect(usual.pinned == [.part(.button(lockButton))])
    let large = Arrangement.of(home, .evening, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored.first == .part(.button(lockButton)))
  }

  @Test func atTheLargestSizesOffersWithNoMainButtonKeepTheirOrder() {
    let offers = [
      PageButton("first", word("What to do"), .quiet),
      PageButton("second", word("Play"), .quiet),
    ]
    let large = Arrangement.of(page(.view, others: offers), .awake, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored == offers.map { .part(.button($0)) })
  }

  @Test func atTheLargestSizesOnlyOneButtonStaysPinned() {
    let others = [PageButton("a", word("Change the times"), .quiet)]
    let two = page(.list, main: keep, others: others)
    #expect(Arrangement.of(two, .evening, .large).pinned.count == 2)
    let large = Arrangement.of(two, .evening, .accessibility5)
    #expect(large.pinned == [.part(.button(keep))])
    #expect(large.anchored == others.map { .part(.button($0)) })
  }

  /// Large words leave no view behind them, and the page is still about one.
  @Test func aPageAboutAWindowShowsItAmongLargeWords() {
    let sea = Page.Picture.window(.openSea, at: TimeOfDay(22))
    let one = Page(PageID("a"), .view, title: word("Open sea"), picture: sea)
    #expect(Arrangement.of(one, .evening, .accessibility5).anchored.last == .window(sea))
    #expect(Arrangement.of(one, .evening, .large).anchored.count == 1)
  }

  /// A thumb reaches the lowest one first, so that's the main one. Only words stand under it.
  @Test func theMainButtonIsTheLowestBlock() {
    let end = PageButton("end", word("End the test"), .quiet)
    let more = PageButton("more", word("More time"), .quiet)
    let skip = PageButton("skip", word("Not now"))
    let asked = Arrangement.of(page(.view, main: keep, others: [end, skip, more]), .day, .large)
    #expect(asked.pinned == [end, more, keep, skip].map { .part(.button($0)) })
  }

  @Test func equalAnswersStandBesideEachOtherWhileTheyFit() {
    let (well, badly) = (
      PageButton("well", word("Well"), .main), PageButton("badly", word("Badly"), .main)
    )
    let skip = PageButton("skip", word("Skip"))
    let ask = page(.view, main: well, others: [badly, skip])
    #expect(
      Arrangement.of(ask, .day, .large).pinned == [.part(.pair(well, badly)), .part(.button(skip))])
    let large = Arrangement.of(ask, .day, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored == [well, badly, skip].map { .part(.button($0)) })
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
}
