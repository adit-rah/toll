import Foundation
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

  @Test func theLastPageAskedForIsTheOneThatComes() {
    var shown = Shown(page("sleep"), now, leaving: slid)
    shown.turn(to: page("plan"), now, leaving: turns)
    shown.turn(to: page("friends"), later, leaving: slid)
    _ = shown.arrive()
    #expect(shown.page == page("friends") && shown.leaving == slid && shown.visit == 1)
    #expect(shown.asked == 2)
  }
}
