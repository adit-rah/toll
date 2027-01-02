import Look
import Pages
import Promises
import Testing

@testable import StageRules

/// A page laid out as the stage does it, with each thing as tall as it's drawn at the usual text.
private struct Laid {
  let room: Room
  let page: Page
  /// The blocks from the top down, with where each begins and how tall it is, from the top of the screen.
  private(set) var things: [(kind: BlockKind, top: Double, height: Double, empty: Empty)] = []
  private(set) var scrolls = false

  /// `heights` are those of everything on the page, in its order.
  init(_ page: Page, _ heights: [Double], _ light: LightLevel = .evening, on phone: Phone = .drawn)
  {
    (room, self.page) = (phone.room(), page)
    let arranged = Arrangement.of(page, light, .large, width: room.between)
    let blocks = arranged.top + arranged.anchored + arranged.pinned
    precondition(blocks.count == heights.count, "\(blocks.count) things")
    let hangs = arranged.top.count
    let pieces = zip(blocks, heights).enumerated().map { place, one in
      Column.Piece(
        one.0.kind, one.0.empty(.large, light, on: page.layout),
        hangs: place >= hangs && place < hangs + arranged.anchored.count, height: one.1)
    }
    let split = hangs + arranged.anchored.count
    let (flow, foot) = (Array(pieces[..<split]), Array(pieces[split...]))
    let under = Column(foot, Column.ends(of: page, foot: foot, in: room), room: 0)
    let footHeight = foot.isEmpty ? (page.tab == nil ? 0 : room.tabs) : under.height
    let least = room.screen - room.top(page) - footHeight
    let over = Column(
      flow, Column.ends(of: page, flow, over: foot, in: room, night: light.isNight), room: least)
    scrolls = over.height > least + 0.01
    let tops =
      over.tops.map { $0 + room.top(page) } + under.tops.map { $0 + room.screen - footHeight }
    things = zip(pieces, tops).map { ($0.kind, $1, $0.height, $0.empty) }
  }

  /// The first letter of the page.
  var begins: Double { things[0].top + things[0].empty.above }
  var ends: Double {
    things.last.map { room.screen - $0.top - $0.height + $0.empty.below } ?? 0
  }
  /// From the letters of each to those of the next.
  var gaps: [Double] {
    zip(things, things.dropFirst()).map {
      $1.top + $1.empty.above - $0.top - $0.height + $0.empty.below
    }
  }
}

private func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.2 }

private func row(_ id: String, _ detail: String? = nil) -> Row {
  Row(id, word(id), detail: detail.map(word), end: .opens(nil))
}

private let main = PageButton("main", word("Main"), .main)
private let quiet = PageButton("quiet", word("Quiet"), .quiet)

@Suite("Where everything on a page stands")
struct ColumnTests {
  @Test("A page with a view stands on its level, and its buttons on the bottom")
  func onTheLand() {
    let (title, lead) = (word("Skip tonight’s lock?"), word("Your apps stay unlocked"))
    let skip = Laid(
      Page(
        PageID("p"), .view, wayOut: .back, title: title, lead: lead, main: main, others: [quiet]),
      [40, 48, 56, 56])
    #expect(near(skip.begins, 539) && near(skip.ends, 34))
    // What's spare is between the words and the buttons.
    #expect(skip.gaps.elementsEqual([20, 75.4, 12], by: near))

    let now = Laid(
      Page(PageID("p"), .view, wayOut: .back, title: title, lead: lead, main: main), [40, 24, 56])
    #expect(near(now.begins, 539))

    let hello = Laid(
      Page(
        PageID("p"), .view, title: title, lead: lead, main: main, finePrint: word("You confirm")),
      [80, 72, 20, 56])
    #expect(near(hello.begins, 539))
    #expect(hello.gaps.elementsEqual([20, 36.9, 32], by: near))

    let later = Laid(
      Page(
        PageID("p"), .view, wayOut: .back, title: title, lead: lead,
        parts: [choices(["a", "b"]), .rows([row("time"), row("skip")])], main: main),
      [40, 24, 72 + 12 + 72, 104, 56])
    #expect(near(later.begins, 398))
    #expect(later.gaps.elementsEqual([20, 32.4, 24, 32], by: near))
  }

  @Test("A page that ends in words or rows ends a little higher, from its letters")
  func endsInRows() {
    let rows = Part.rows([row("up"), row("play"), row("call")])
    let night = Laid(
      Page(
        PageID("p"), .view, wayOut: .back, title: word("t"), lead: word("l"), parts: [rows],
        light: .awakeAtNight), [40, 56, 192], .awake)
    #expect(near(night.begins, 539) && near(night.ends, 38))
  }

  @Test("A title stands at one height on every page for reading, with a way back and without")
  func titles() {
    let rows = Part.rows([row("a"), row("b")])
    let heights = [40.0, 104]
    let own = Laid(Page(PageID("p"), .list, title: word("t"), parts: [rows]), heights)
    let under = Laid(
      Page(PageID("p"), .list, wayOut: .back, title: word("t"), parts: [rows]), heights)
    #expect(near(own.begins, 124) && near(under.begins, 124))
    let small = Laid(
      Page(PageID("p"), .list, title: word("t"), parts: [rows]), heights, on: .se)
    #expect(near(small.begins, 85))
  }

  @Test("Over the tabs everything ends at one height", arguments: Phone.all)
  func overTheTabs(_ phone: Phone) {
    let time = Part.bigTime(
      above: word("Apps lock at"), value: word("11:10 pm"), below: word("Left"), locked: false,
      opens: nil)
    let home = Laid(
      Page(
        .tonight, .home, parts: [time, .rows([row("a"), row("b"), row("c")])], main: quiet,
        tab: .tonight), [142, 144, 56], on: phone)
    #expect(near(home.ends, phone.height < 700 ? 98 : 107))
    #expect(near(home.gaps[1], 24) && !home.scrolls)
    // The words stay in the sky, and only what hangs is on the land.
    #expect(near(home.begins, home.room.begins(home.page)))
  }

  @Test("A list by itself on Tonight ends further from the tabs, and further still after the lock")
  func listOverTheTabs() {
    func ends(locked: Bool, _ light: LightLevel, on phone: Phone = .drawn) -> Double {
      let time = Part.bigTime(
        above: word("Apps"), value: word("7:00 am"), below: word("Calls"), locked: locked,
        opens: nil)
      let rows = Part.rows([row("a", locked ? "b" : nil), row("c", locked ? "d" : nil)])
      return Laid(
        Page(.tonight, .home, parts: [time, rows], tab: .tonight), [142, locked ? 168 : 96], light,
        on: phone
      ).ends
    }
    #expect(near(ends(locked: false, .day), 83 + 32))
    #expect(near(ends(locked: true, .locked), 83 + 48))
    // The smallest screen keeps its moon in sight over "Undo".
    #expect(near(ends(locked: true, .locked, on: .se), 74 + 32))
  }

  @Test("Tonight's big words are as large as a title once the text is large, and a time never is")
  func bigWords() {
    for words in ["Locking is off", "Nothing locks yet", "Unlocked"] {
      #expect(BigNumber.style(words, home: true, .large) == .hero)
      #expect(BigNumber.style(words, home: true, .accessibility5) == .title)
    }
    for time in ["11:10 pm", "7 h 13 min"] {
      #expect(BigNumber.style(time, home: true, .accessibility5) == .hero)
      #expect(BigNumber.style(time, home: false, .accessibility5) == .number)
    }
  }

  @Test("Words that would leave the view no sky begin at the top, as on a page for reading")
  func noView() {
    let page = Page(
      PageID("p"), .view, wayOut: .back, title: word("t"), lead: word("l"), main: main)
    for lines in stride(from: 24.0, through: 900, by: 12) {
      let laid = Laid(page, [40, lines, 56])
      let isRead = near(laid.begins, laid.room.begins(page))
      let isOnALevel = [302, 398, 539].contains { (-16.1...0.1).contains(laid.begins - $0) }
      #expect(isRead || isOnALevel, "\(lines)")
      #expect(!laid.scrolls || isRead)
    }
  }

  @Test("Large words have the view between them, as long as what's under it is seen to be there")
  func largeWords() {
    func tops(_ words: Double) -> [Double] {
      let pieces = [
        Column.Piece(.other, .none, hangs: false, height: words),
        Column.Piece(.list, .none, hangs: true, height: 120),
        Column.Piece(.button, .none, hangs: true, height: 92),
      ]
      return Column(
        pieces, on: .home, begins: 17, ends: 24, room: 700, between: Metrics.View.amongLargeWords
      ).tops
    }
    #expect(near(tops(60)[1], 17 + 60 + Metrics.View.amongLargeWords))
    #expect(near(tops(200)[1] + 120, 700 - StageNumbers.fadeOverFoot))
    #expect(near(tops(500)[1], 17 + 500 + Gap.introduces.rawValue))
  }

  @Test("After the lock a page keeps its view, and paper and lists never have one")
  func whoHasAView() {
    let room = Phone.drawn.room()
    func has(_ layout: Page.Layout, _ light: Page.Light, land: Double = 500) -> Bool {
      let page = page(layout, light: light)
      return room.hasView(page, words: 200, land: MeasuredLand(land, on: page, in: room))
    }
    #expect(has(.view, .awakeAtNight) && has(.view, .usual) && has(.home, .usual))
    #expect(!has(.view, .paper) && !has(.list, .usual) && !has(.view, .usual, land: 140))
    #expect(!has(.home, .usual, land: 140))
    let large = Phone.drawn.room(.accessibility5)
    let land = MeasuredLand(500, on: page(.home), in: large)
    #expect(large.hasView(page(.home), words: 200, land: land))
    #expect(!large.hasView(page(.home), words: 400, land: land))
  }

  @Test("What Tonight asks stands as near the lines over it as a button does")
  func answersUnderRows() {
    #expect(BlockKind.gap(.list, .answers, on: .home) == BlockKind.gap(.list, .button, on: .home))
    #expect(BlockKind.gap(.list, .answers, on: .view) == .introduces)
  }

  @Test("Tonight's rows end further over the tabs than its buttons, and further still at night")
  func rowsOverTheTabs() {
    let rows = Page(
      .tonight, .home, title: word("T"), parts: [.rows([row("a", "b")])], tab: .tonight)
    #expect(near(Laid(rows, [40, 84], .locked).ends, 131))
    #expect(near(Laid(rows, [40, 72]).ends, 115))
  }

  @Test("The button stands closer to the keyboard than to the bottom of the screen")
  func overTheKeyboard() {
    let writing = page(.list, main: main)
    for phone in Phone.all {
      let up = Room(
        width: phone.width, height: phone.height - phone.top - 260, safeTop: phone.top,
        safeBottom: 260, text: .large)
      #expect(up.ends(writing, with: .button) == 16 && up.screen == phone.height)
    }
    #expect(Phone.drawn.room().ends(writing, with: .button) == 34)
    #expect(Phone.se.room().ends(writing, with: .button) == 16)
  }

  @Test("Nothing stands over anything else, at every size of text", arguments: TextSize.allCases)
  func inOrder(_ text: TextSize) {
    for above in BlockKind.allCases {
      for below in BlockKind.allCases {
        for layout in [Page.Layout.home, .view, .list] {
          let gap = BlockKind.gap(above, below, on: layout)
          #expect(gap.rawValue >= Gap.blocks.rawValue)
        }
      }
    }
    #expect(BlockKind.gap(.heading, .list, on: .list) == .words)
    #expect(BlockKind.gap(.list, .heading, on: .list) == .groups)
  }

  @Test("Rows stand under their heading by their letters, in the room they have over them")
  func underAHeading() {
    let settings = Laid(
      Page(
        PageID("p"), .list, title: word("t"),
        parts: [
          .smallHeading(word("h")), .rows([row("a"), row("b")]), .smallHeading(word("h")),
          .rows([row("a")]),
        ]), [40, 20, 104, 20, 52])
    #expect(settings.gaps.elementsEqual([32, 20, 48, 20], by: near))
  }

  @Test("Rows that are only read go on into the next, and a time into its day")
  func goesOn() {
    let read = Row("sure", word("a"), detail: word("b"), end: .nothing(word("c")))
    let time = Part.bigTime(
      above: word("6 apps lock"), value: word("7:00 am"), below: word("b"), locked: true,
      opens: nil)
    let laid = Laid(
      Page(
        PageID("p"), .list, title: word("t"),
        parts: [time, .heading(word("h")), .rows([read]), .rows([row("a")])]),
      [40, 100, 26, 72, 52])
    #expect(laid.gaps.elementsEqual([32, 32, 20, 32], by: near))
  }

  @Test(
    "At the largest text a heading and its row are two lines apart, and a block's edge is its own")
  func neverOver() {
    let heading = Empty(.smallHeading, at: .accessibility5)
    let list = Part.rows([row("a")]).empty(.accessibility5, .evening, on: .list)
    #expect(Gap.words.between(heading, list) == -list.bare)
    #expect(Gap.byButton.between(.none, list) == 0)
  }

  @Test("Tonight's view keeps its place, unless what's on the land needs more")
  func tonight() {
    let room = Phone.drawn.room()
    #expect(room.tonight(nil) == 539 && room.tonight(600) == 539 && room.tonight(420) == 420)
    #expect(Phone.se.room().tonight(nil) == 378)
  }

  @Test func aPageStandsWhereItStoodWithTheClockHidden() {
    func small(_ height: Double, _ top: Double) -> Room {
      Room(width: 375, height: height, safeTop: top, safeBottom: 0, text: .large)
    }
    #expect(small(667, 0) == small(647, 20))
  }
}
