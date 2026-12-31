import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ShownTests {
  private let now = moment(21)
  private let later = moment(22)
  private let slid = Leaving(Movement.push.motion(MoveSettings()), back: true)
  private let turns = Leaving(Movement.tilt.motion(MoveSettings()), back: false)

  private func page(_ id: String, _ title: String = "A") -> Page {
    Page(PageID(id), .list, title: word(title))
  }

  /// Your sleep had slid in, and Your plan is under another picture: the list mustn't slide off.
  @Test func thePageGoingHearsHowItLeavesBeforeTheNextOneComes() {
    var shown = Shown(page("sleep"), now, leaving: slid)
    shown.turn(to: page("plan"), later, leaving: turns)
    #expect(shown.page == page("sleep") && shown.leaving == turns && shown.visit == 0)
    let comes = shown.arrive()
    #expect(comes && shown.page == page("plan") && shown.now.now == later.now && shown.visit == 1)
    let again = shown.arrive()
    #expect(!again && shown.visit == 1)
  }

  /// With Reduce Motion nothing sinks, and the evening was night in one frame.
  @Test func aPageThatFadesTakesItsPictureAlong() {
    var shown = Shown(page("lock-now"), now, leaving: slid)
    shown.turn(to: page("goodnight"), later, leaving: turns)
    _ = shown.arrive()
    #expect(shown.pictures == 0)
    let fades = Leaving(Movement.set.motion(MoveSettings(reduceMotion: true)), back: false)
    shown.turn(to: page("tonight"), later, leaving: fades)
    _ = shown.arrive()
    #expect(shown.pictures == 1)
  }

  /// Under a finger that dragged a page back there was nothing until it let go.
  @Test func thePageAFingerUncoversIsTheOneThatComes() throws {
    var shown = Shown(page("apps"), now, leaving: slid)
    shown.uncover(page("settings"), now, scrolled: 40)
    let under = try #require(shown.under)
    #expect(shown.sheets.map(\.page.id.rawValue) == ["settings", "apps"])
    #expect(under.isBeside && under.scrolled == 40 && !shown.sheets[1].isBeside)
    #expect(under.visit != shown.visit && under.pictures != shown.pictures)
    let dragged = Leaving(slid.motion, back: true, dragged: true)
    shown.turn(to: page("settings", "B"), later, leaving: dragged)
    let comes = shown.arrive()
    #expect(comes && shown.page == page("settings", "B") && shown.under == nil)
    #expect(shown.visit == under.visit && shown.pictures == under.pictures)
    // The next page to leave wasn't dragged.
    #expect(!shown.leaving.dragged)
  }

  /// With Reduce Motion the screen was empty for as long as the next page took to be drawn.
  @Test func theOldPageStandsUntilTheNextOneIsDrawn() throws {
    let asOne = Leaving(
      Movement.step.motion(MoveSettings(reduceMotion: true)), back: false, asOne: true)
    var shown = Shown(page("tonight"), now, leaving: slid)
    func goes(to id: String) {
      shown.turn(to: page(id), now, leaving: asOne)
      _ = shown.arrive()
    }
    let none = shown.pass()
    #expect(!none && !shown.waits && shown.seen?.page == page("tonight"))
    goes(to: "sleep")
    #expect(shown.sheets.map(\.page.id.rawValue) == ["tonight", "sleep"])
    #expect(shown.sheets.map(\.isOnShow) == [false, true])
    #expect(shown.waits && shown.seen?.page == page("tonight") && shown.goes?.visit == 0)
    #expect(shown.visit == 1 && shown.pictures == 1)

    // Another one asked for before the first was seen is a page of its own, and the same one goes.
    goes(to: "settings")
    #expect(shown.sheets.map(\.page.id.rawValue) == ["tonight", "settings"])
    #expect(shown.waits && shown.visit == 2 && shown.pictures == 2)
    // What changes meanwhile is drawn there, and the old page stays as it was.
    shown.draw(page("settings", "B"), later)
    #expect(shown.goes?.page == page("tonight") && shown.goes?.now.now == now.now)

    let first = shown.pass()
    let second = shown.pass()
    #expect(first && !second && !shown.waits && shown.seen?.page == page("settings", "B"))
    #expect(shown.sheets.count == 2)
    shown.passed()
    #expect(shown.sheets.count == 1 && !shown.passes && shown.visit == 2)
  }

  /// Each by a clock of its own, they were seen over each other on a phone with little time.
  @Test func oneNumberSaysWhatIsSeenOfBothPages() throws {
    var shown = Shown(page("tonight"), now, leaving: slid)
    let asOne = Leaving(
      Movement.step.motion(MoveSettings(reduceMotion: true)), back: false, asOne: true)
    shown.turn(to: page("sleep"), now, leaving: asOne)
    _ = shown.arrive()
    let (old, new) = (try #require(shown.goes), try #require(shown.top))
    for step in 0...100 {
      let way = Double(step) / 100
      let (one, two) = (old.shows(at: way, leaves: 0.35), new.shows(at: way, leaves: 0.35))
      #expect(one == 0 || two == StageNumbers.unseen, "\(way)")
      #expect((0...1).contains(one) && (0...1).contains(two))
    }
    #expect(old.shows(at: 0, leaves: 0.35) == 1 && new.shows(at: 1, leaves: 0.35) == 1)
  }

  /// After a stop the page that came stood in its place, over the one that hadn't begun to go.
  @Test func thePageThatWasDraggedOffIsDrawnUntilItsOutOfSight() throws {
    var shown = Shown(page("apps"), now, leaving: slid)
    func letGo() {
      shown.uncover(page("settings"), now, scrolled: 0)
      shown.turn(
        to: page("settings"), later, leaving: Leaving(slid.motion, back: true, dragged: true))
      _ = shown.arrive()
    }
    letGo()
    #expect(shown.sheets.map(\.page.id.rawValue) == ["apps", "settings"])
    #expect(shown.sheets.map(\.isBeside) == [false, true])
    #expect(shown.sheets.map(\.isOnShow) == [false, true])
    #expect(shown.left?.visit == 0 && shown.top?.visit == 1)
    shown.forgetLeft()
    #expect(shown.sheets.count == 1 && shown.top?.isBeside == false && shown.visit == 1)
    // Another finger at once, or another page, and there's no second one behind.
    letGo()
    shown.uncover(page("tonight"), now, scrolled: 0)
    #expect(shown.sheets.map(\.page.id.rawValue) == ["tonight", "settings"])
    letGo()
    shown.turn(to: page("friends"), later, leaving: turns)
    _ = shown.arrive()
    #expect(shown.sheets.map(\.page.id.rawValue) == ["friends"])
  }

  @Test func aPageGoesBackToTheRightAndOnToTheLeft() {
    #expect(slid.goes == 1 && Leaving(slid.motion, back: false).goes == -1)
  }

  /// The lock turns, or a widget asks for a page, with a finger half way.
  @Test func anotherPageThanTheOneUncoveredIsDrawnAnew() throws {
    var shown = Shown(page("apps"), now, leaving: slid)
    shown.uncover(page("settings"), now, scrolled: 0)
    let under = try #require(shown.under)
    shown.turn(to: page("tonight"), later, leaving: turns)
    _ = shown.arrive()
    #expect(shown.under == nil && shown.visit > under.visit)
  }

  /// The hour turns the picture and the words of the page a finger holds. It stays under the finger, no
  /// picture is taken for another, and let go the page beside it comes.
  @Test func theHourTurnsUnderAFinger() throws {
    func help(_ hour: Page.SkyLight) -> Page { Page(PageID("help"), .view, skyLight: hour) }
    var shown = Shown(help(.byTheClock), now, leaving: slid)
    shown.uncover(page("settings"), now, scrolled: 0)
    let (visit, under) = (shown.visit, try #require(shown.under))
    for hour in [Page.SkyLight.standing(0.8), .standing(0.2)] {
      shown.draw(help(hour), later)
      #expect(shown.visit == visit && shown.under?.visit == under.visit)
      #expect(shown.page == help(hour) && shown.pictures != under.pictures)
    }
    shown.turn(
      to: page("settings", "C"), later, leaving: Leaving(slid.motion, back: true, dragged: true))
    _ = shown.arrive()
    #expect(shown.visit == under.visit && shown.page == page("settings", "C"))
    #expect(Set(shown.sheets.map(\.pictures)).count == shown.sheets.count)
    shown.forgetLeft()
    #expect(shown.sheets.count == 1)
  }

  /// Let go too soon, taken again before it was back, and let go again.
  @Test func letGoTooSoonThePageStaysAsItWas() {
    var shown = Shown(page("apps"), now, leaving: slid)
    for _ in 0..<3 {
      shown.uncover(page("settings"), now, scrolled: 0)
      #expect(shown.sheets.count == 2 && shown.under?.visit == 1)
    }
    shown.cover()
    #expect(shown.sheets.map(\.page.id.rawValue) == ["apps"])
    #expect(shown.visit == 0 && shown.pictures == 0)
  }

  /// The arrow, tapped while the page was still on its way back from a finger.
  @Test func thePageUncoveredIsntTakenAwayAsItComes() {
    var shown = Shown(page("apps"), now, leaving: slid)
    shown.uncover(page("settings"), now, scrolled: 0)
    shown.turn(
      to: page("settings"), later, leaving: Leaving(slid.motion, back: true, dragged: true))
    shown.cover()
    _ = shown.arrive()
    #expect(shown.visit == 1 && shown.pictures == 1 && shown.page == page("settings"))
  }

  /// The clock or a friend's note, in the moment before the next page comes.
  @Test func whatIsNewWhileAPageIsOnItsWayComesWithIt() {
    var shown = Shown(page("sleep"), now, leaving: slid)
    shown.turn(to: page("plan"), now, leaving: turns)
    shown.draw(page("plan", "B"), later)
    #expect(shown.page == page("sleep") && shown.newest.page == page("plan", "B"))
    _ = shown.arrive()
    #expect(shown.page == page("plan", "B") && shown.now.now == later.now)
    shown.draw(page("plan", "C"), later)
    #expect(shown.page == page("plan", "C") && shown.visit == 1)
  }

  /// A yes in the moment before the next page comes is a yes to the offer on the screen.
  @Test func aTapIsAboutThePageThatIsSeenAndAnAnswerAboutTheNewest() {
    var shown = Shown(page("tonight"), now, leaving: slid)
    shown.turn(to: page("tonight", "B"), later, leaving: turns)
    #expect(shown.read(by: .tap("yes")).now == now.now)
    #expect(shown.read(by: .answered(.notifications, true)).now == later.now)
    _ = shown.arrive()
    #expect(shown.read(by: .tap("yes")).now == later.now)
  }

  @Test func theLastPageAskedForIsTheOneThatComes() {
    var shown = Shown(page("sleep"), now, leaving: slid)
    shown.turn(to: page("plan"), now, leaving: turns)
    shown.turn(to: page("friends"), later, leaving: slid)
    _ = shown.arrive()
    #expect(shown.page == page("friends") && shown.leaving == slid && shown.visit == 1)
    #expect(shown.asked == 2)
  }

  /// From 7:00 am on "How sleep works" to 9:30 pm on the plan, the sky turned in one frame.
  @Test func anotherPictureTakesItsPlaceAndTheSameOneStays() {
    func page(
      _ id: String, _ layout: Page.Layout = .home, hour: Int, above: String = "A"
    ) -> Page {
      let window = moment(12).window
      return Page(
        PageID(id), layout, title: word(id),
        parts: [
          .bigTime(above: word(above), value: word("7"), below: nil, locked: false, opens: nil)
        ],
        picture: .window(window, at: TimeOfDay(hour)))
    }
    var shown = Shown(page("learn", hour: 7), now, leaving: turns)
    func turn(to page: Page) -> Int {
      let before = shown.pictures
      shown.turn(to: page, now, leaving: turns)
      #expect(shown.pictures == before)
      _ = shown.arrive()
      return shown.pictures - before
    }
    #expect(turn(to: page("plan", hour: 21)) == 1)
    #expect(turn(to: page("line", hour: 21)) == 0)
    #expect(turn(to: page("apart", .list, hour: 21)) == 1)
    #expect(turn(to: page("line", .view, hour: 21)) == 1)
    // On a page that stays: with new words, as "Next" does, and under the same ones, as in the shop.
    let before = shown.pictures
    shown.draw(page("line", .view, hour: 21), later)
    #expect(shown.pictures == before)
    shown.draw(page("line", .view, hour: 14), later)
    #expect(shown.pictures == before)
    shown.draw(page("line", .view, hour: 7, above: "B"), later)
    #expect(shown.pictures == before + 1)
  }

  /// Down, the view goes to where the old words are, and they're gone by then. Up, it's off the new ones'
  /// place soonest.
  @Test func theViewNeverSlidesOverWords() {
    let leaving = Leaving(Movement.step.motion(MoveSettings()), back: true, toView: true)
    #expect(leaving.viewMoves(from: 200, to: 300).from == leaving.wordsCome.from)
    #expect(leaving.viewMoves(from: 300, to: 200).from == 0)
  }
}
