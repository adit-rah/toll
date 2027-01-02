import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ArrangementTests {
  let answers = choices(["It’s urgent", "5 minutes", "I can’t sleep"])
  let keep = PageButton("keep", word("Keep them locked"), .main)

  /// The title stands on its level, and what's spare goes between the words and what a thumb is for.
  @Test(arguments: [LightLevel.evening, .day, .locked, .awake])
  func underAViewTheWordsAreReadFirstAndTheAnswersStandLow(_ light: LightLevel) {
    let ask = Page(
      PageID("p"), .view, title: word("t"), lead: word("l"), parts: [.heading(word("h")), answers],
      main: keep)
    let arranged = Arrangement.of(ask, light, .large)
    #expect(arranged.top.map(\.kind) == [.title, .lead])
    #expect(arranged.anchored.map(\.kind) == [.heading, .answers])
    #expect(arranged.pinned == [.part(.button(keep))])
  }

  /// With nothing between its words and its buttons, the buttons were taken for the land, and the view
  /// stood over them with the words across it.
  @Test func theLandBeginsAtTheFirstWordUnderAView() {
    func land(_ layout: Page.Layout, _ parts: [Part], title: Phrase? = nil) -> Arrangement.Land {
      Arrangement.of(
        Page(PageID("p"), layout, title: title, parts: parts, main: keep), .day, .large
      )
      .land(layout, stays: true)
    }
    let ticks = choices(["a", "b"], many: true)
    #expect(land(.view, [ticks], title: word("t")) == .top)
    #expect(land(.view, [answers], title: word("t")) == .top)
    #expect(land(.view, []) == .foot && land(.home, []) == .foot)
    #expect(land(.home, [.rows([Row("r", word("r"))])], title: word("t")) == .hangs)
  }

  /// Which parts of a page with a view stand low, by the last letters of each.
  @Test func onlyWhatsTappedAndWhatsSaidByItStandsLow() {
    let words = Part.words(word("w"))
    let note = Part.note(word("n"))
    let opens = Part.rows([Row("r", word("r"), end: .opens(nil))])
    let read = Part.rows([Row("r", word("r"), end: .nothing(nil))])
    let ticks = choices(["a", "b"], many: true)
    let wheel = Part.timePicker(id: "t", name: word("t"), value: TimeOfDay(22))
    let chart = Part.chart(Chart(.dots, marks: [], lines: [], spoken: word("c")))
    let progress = Part.progress(done: 1, of: 2, spoken: word("p"))
    func low(_ parts: [Part], lead: Bool = true, main: PageButton? = lockButton) -> Int {
      Arrangement.of(
        Page(
          PageID("p"), .view, title: word("t"), lead: lead ? word("l") : nil, parts: parts,
          main: main), .evening, .large
      ).anchored.count
    }
    // A sentence about the button stays over it. Without a button there's nothing it's about.
    #expect(low([words]) == 1 && low([words], main: nil) == 0 && low([words], lead: false) == 0)
    #expect(low([words, words, note]) == 1)
    // What explains a picture, a wheel or boxes to tick stays with them.
    for first in [chart, wheel, ticks, read] {
      #expect(low([first]) == 0 && low([first, words]) == 0)
    }
    #expect(low([answers, note]) == 2 && low([words, opens]) == 1 && low([ticks, opens]) == 1)
    #expect(low([words, words, progress], lead: false) == 1)
    let off = PageButton("lock", word("Lock"), .main, enabled: false)
    #expect(low([wheel, note], main: off) == 1)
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

  /// What the page is for is never hidden half by its button.
  @Test func atTheLargestSizesTheButtonStaysPutOnlyUnderAWholeFirstRow() {
    let apps = Part.rows([Row("messages", word("Messages")), Row("maps", word("Maps"))])
    let open = page(.list, parts: [.note(word("n")), apps], main: keep)
    var sight = InSight()
    (sight.height, sight.room) = (700, 480)
    for (ends, fits) in [(330.0, true), (360, false)] {
      // The button is 100 points high: part of what scrolls, or under a room that's as much smaller.
      (sight.firstEnds, sight.buttonsBegin) = (ends, 600)
      #expect(Arrangement.of(open, .evening, .accessibility5).staysPut(sight) == fits)
      #expect(Arrangement.of(open, .evening, .large).staysPut(sight))
      var under = sight
      (under.height, under.room, under.buttonsBegin) = (600, 380, nil)
      #expect(Arrangement.of(open, .evening, .accessibility5).staysPut(under) == fits)
      // Nothing but words over it, or a button that has to be there from the start.
      let words = page(.list, parts: [.words(word("w")), .done(word("d"))], main: keep)
      let pinned = Page(PageID("p"), .list, parts: [apps], main: keep, pinsMain: true)
      #expect(Arrangement.of(words, .evening, .accessibility5).staysPut(sight))
      #expect(Arrangement.of(pinned, .evening, .accessibility5).staysPut(sight))
    }
    #expect(!Arrangement.of(open, .evening, .accessibility5).staysPut(InSight()))
    // Just put among what scrolls, and not measured there.
    (sight.firstEnds, sight.buttonsBegin) = (330, InSight().buttonsBegin)
    #expect(!Arrangement.of(open, .evening, .accessibility5).staysPut(sight))
    sight.height = 480
    #expect(Arrangement.of(open, .evening, .accessibility5).staysPut(sight))
  }

  /// What the button covers is the empty part of the field. Put after it, the keyboard cut it off or hid it,
  /// and nobody could finish.
  @Test func whereSomeoneWritesTheButtonStaysOverTheKeyboard() {
    let field = Part.field(id: "f", value: "", prompt: word("Write it here"), spoken: false)
    let rows = Part.rows([Row("help", word("Call or text for help"))])
    var sight = InSight()
    (sight.height, sight.room, sight.firstEnds, sight.buttonsBegin) = (700, 300, 400, 600)
    for parts in [[field], [field, rows], [rows, field]] {
      let writes = page(.list, parts: parts, main: keep)
      #expect(Arrangement.of(writes, .evening, .accessibility5).staysPut(sight))
      #expect(Arrangement.of(writes, .evening, .accessibility5).staysPut(InSight()))
    }
    #expect(
      !Arrangement.of(page(.list, parts: [rows], main: keep), .evening, .accessibility5)
        .staysPut(sight))
  }

  /// Large words leave no view behind them, and the page is still about one.
  @Test func aPageAboutAWindowShowsItAmongLargeWords() {
    let sea = Page.Picture.window(.openSea, at: TimeOfDay(22))
    let one = Page(PageID("a"), .view, title: word("Open sea"), picture: sea)
    #expect(Arrangement.of(one, .evening, .accessibility5).anchored.last == .window(sea))
    #expect(Arrangement.of(one, .evening, .large).anchored.isEmpty)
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

  @Test func overTheTabsALargeButtonScrollsWithItsPage() {
    let rows = Part.rows([Row("sam", word("Sam"))])
    let button = PageButton("all", word("Say goodnight to everyone"), .quiet)
    for tabbed in [
      Page(PageID("friends"), .list, parts: [rows], main: button, tab: .friends),
      Page(PageID("friends"), .list, parts: [rows], others: [button], tab: .friends),
    ] {
      #expect(Arrangement.of(tabbed, .evening, .large).pinned.count == 1)
      let large = Arrangement.of(tabbed, .evening, .accessibility5)
      #expect(large.pinned.isEmpty && large.anchored.last == .part(.button(button)))
    }
  }
}
