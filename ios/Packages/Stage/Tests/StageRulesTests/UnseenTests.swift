import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

/// With Reduce Motion the next page waits unseen. Whatever is asked for in between, in whatever order,
/// there's one page that's seen, no two are taken for each other, and nothing is left waiting.
@Suite struct UnseenTests {
  private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
      state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return state ^ (state >> 29)
    }
  }

  private let names = ["tonight", "settings", "list", "question"]

  private func page(_ id: String) -> Page {
    Page(PageID(id), id == "question" ? .view : .list, title: word(id))
  }

  @Test(arguments: 0..<400) func whateverIsAskedForInBetween(_ seed: Int) throws {
    var dice = Dice(state: UInt64(seed + 1) &* 0x9E37_79B9_7F4A_7C15)
    var shown = Shown(
      page("tonight"), moment(21),
      leaving: Leaving(Movement.step.motion(MoveSettings()), back: false))
    var (asked, less, said) = ("tonight", true, [String]())
    for _ in 0..<60 {
      let (visit, before) = (shown.visit, shown.seen?.page.id)
      switch Int.random(in: 0..<10, using: &dice) {
      case 0, 1, 2:
        asked = names.randomElement(using: &dice) ?? "list"
        let motion = Movement.step.motion(MoveSettings(reduceMotion: less))
        let dragged = shown.under != nil && Bool.random(using: &dice)
        if dragged, let under = shown.under { asked = under.page.id.rawValue }
        shown.turn(
          to: page(asked), moment(21),
          leaving: Leaving(
            motion, back: dragged, dragged: dragged, asOne: less || shown.goes != nil))
        said.append("ask \(asked)")
      case 3, 4:
        // The stage lets the one that's coming in first.
        if !shown.passes, shown.arrive() {
          said.append("arrive")
          #expect(shown.visit > visit, "\(said)")
          if shown.waits { #expect(shown.seen?.page.id == before, "\(said)") }
        }
      case 5: if shown.pass() { said.append("pass") }
      case 6:
        if shown.passes {
          shown.passed()
          said.append("passed")
        }
      case 7:
        if shown.goes == nil {
          shown.uncover(page("tonight"), moment(21), scrolled: 0)
          said.append("uncover")
        }
      case 8:
        shown.cover()
        shown.forgetLeft()
        said.append("let go")
      default:
        less.toggle()
        said.append("less \(less)")
      }
      let sheets = shown.sheets
      #expect(Set(sheets.map(\.visit)).count == sheets.count, "\(said)")
      #expect(Set(sheets.map(\.pictures)).count == sheets.count, "\(said)")
      #expect(sheets.count { $0.isOnShow } == 1, "\(said)")
      let seen = sheets.filter { $0.shows(turned: false) == 1 && !$0.isBeside && $0.place != .left }
      if shown.waits { #expect(seen.map(\.visit) == [shown.goes?.visit], "\(said)") }
    }
    if shown.passes { shown.passed() }
    _ = shown.arrive()
    _ = shown.pass()
    if shown.passes { shown.passed() }
    shown.forgetLeft()
    shown.cover()
    #expect(shown.sheets.map(\.page.id.rawValue) == [asked], "\(said)")
  }
}
