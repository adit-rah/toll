import Look
import Pages
import Promises
import Testing

@testable import StageRules

/// Titles stood at 52 heights, because each fell out of how much was on its page. Now there are four.
@Suite("Which level a page stands on") struct LevelTests {
  private static func page(_ flow: Page.Flow? = nil, _ layout: Page.Layout = .view) -> Page {
    Page(PageID("p"), layout, wayOut: .back, title: word("t"), lead: word("l"), flow: flow)
  }

  /// Where a page begins whose words and buttons need `tall`, from its first letter to the bottom.
  private func begins(
    _ page: Page, _ tall: Double, on phone: Phone = .drawn, _ text: TextSize = .large,
    has level: Level? = nil
  ) -> (at: Double, level: Level) {
    let room = phone.room(text)
    let button = 56.0
    let pieces = [
      Column.Piece(.other, .none, hangs: false, height: tall - button - 60),
      Column.Piece(.other, .none, hangs: true, height: button),
    ]
    let ends = Column.ends(of: page, pieces, over: [], in: room, has: level)
    let under = Gap.introduces.rawValue + ends.ends
    var fitted = pieces
    fitted[0].height = tall - button - under
    let column = Column(fitted, ends, room: room.screen - room.top(page))
    let at = column.tops[0] + room.top(page)
    return (at, MeasuredLand(at, on: page, in: room).level)
  }

  @Test("A page takes the lowest level that holds all of it")
  func byHowMuchIsOnIt() {
    let page = Self.page()
    let fits: [(Double, Double, Level)] = [
      (120, 539, .low), (313, 539, .low), (329, 523, .low), (330, 398, .middle),
      (454, 398, .middle), (470, 382, .middle), (471, 302, .high), (550, 302, .high),
      (566, 286, .high), (567, 124, .reading), (900, 124, .reading),
    ]
    for (tall, at, level) in fits {
      let found = begins(page, tall)
      #expect(abs(found.at - at) < 0.1 && found.level == level, "\(tall): \(found)")
    }
  }

  @Test("The levels on each phone", arguments: Phone.all)
  func onEachPhone(_ phone: Phone) {
    let found = [Level.low, .middle, .high].map { phone.room().stands($0) }
    let wanted: [Double] =
      switch phone.name {
      case "SE": [378, 211, 168]
      case "15": [539, 398, 302]
      case "17": [561, 420, 324]
      default: [643, 502, 406]
      }
    #expect(found == wanted)
    // There's sky over the highest of them, and Tonight's view stands on the lowest.
    let room = phone.room()
    #expect(wanted[2] - Metrics.View.wordsMayRise >= room.highestLand(Self.page()) - 13)
    #expect(room.tonight(nil) == wanted[0])
  }

  @Test("In a flow the title and the view stay where they are", arguments: Page.Flow.allCases)
  func inAFlow(_ flow: Page.Flow) {
    let level: Level = [.setup, .review].contains(flow) ? .high : .middle
    for phone in Phone.all {
      let stands = phone.room().stands(level)
      for tall in stride(from: 100.0, through: level == .high ? 490 : 450, by: 10) {
        let found = begins(Self.page(flow), tall, on: phone)
        #expect(found.at == stands && found.level == level, "\(phone) \(tall)")
      }
    }
    // Only a page that doesn't fit goes higher.
    #expect(begins(Self.page(flow), 540).level == .high)
  }

  /// iPhone's question came back, and the title moved 18 points.
  @Test("A page that's open keeps its level, whatever comes and goes on it")
  func whileItsOpen() {
    let page = Self.page()
    for level in [Level.low, .middle, .high] {
      let stands = Phone.drawn.room().stands(level)
      for tall in stride(
        from: 100.0, through: level == .low ? 313 : level == .middle ? 454 : 550, by: 9)
      {
        let found = begins(page, tall, has: level)
        #expect(found.at == stands && found.level == level)
      }
    }
    // Words that have no room under it are read all the same.
    #expect(begins(page, 400, has: .low).level == .middle)
    #expect(begins(page, 200, has: .reading).level == .reading)
  }

  @Test("Large words stand on the bottom and keep the view that's left over them")
  func largeWords() {
    let short = begins(Self.page(.setup), 500, .accessibility5)
    #expect(short.at == 352 && short.level == .byItsWords)
    #expect(begins(Self.page(), 800, .accessibility5).level == .reading)
  }

  @Test("A page for reading has no level, and paper has no view")
  func forReading() {
    #expect(begins(Self.page(nil, .list), 200).at == 124)
    let paper = Page(PageID("p"), .view, title: word("t"), light: .paper)
    #expect(begins(paper, 200).level == .reading)
  }

  /// "Lock now" had another sky than the page it was opened from, 122 points lower.
  @Test("What opens from Tonight on its level has the whole of its sky")
  func tonightsSky() {
    let room = Phone.drawn.room()
    let home = Page(.tonight, .home, tab: .tonight)
    func land(_ page: Page, _ first: Double) -> MeasuredLand {
      room.land(MeasuredLand(first, on: page, in: room), on: page)
    }
    let tonight = land(home, 560)
    for first in [523.0, 539] {
      let low = land(Self.page(), first)
      #expect(low.begins == tonight.begins && low.hasTonightsView && tonight.hasTonightsView)
      #expect(Self.page().hasTonightsSky(low) && Self.page().light(over: low) == .byTheClock)
    }
    let middle = land(Self.page(), 398)
    #expect(!middle.hasTonightsView && Self.page().light(over: middle) == .absent)
    // One with a picture, an hour or a light of its own stands there too, and keeps those.
    let low = land(Self.page(), 539)
    let friends = Page(PageID("p"), .view, title: word("t"), skyLight: .standing(2))
    let hour = Page(PageID("p"), .view, title: word("t"), evening: 0)
    #expect(!friends.hasTonightsSky(low) && friends.light(over: low) == .standing(2))
    #expect(!hour.hasTonightsSky(low))
  }
}
