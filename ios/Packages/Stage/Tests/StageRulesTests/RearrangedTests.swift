import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct RearrangedTests {
  private func names(_ parts: [Part]) -> [String] { parts.map(Block.part).names }
  private func rows(_ ids: String...) -> Part { .rows(ids.map { Row($0, word($0)) }) }

  /// A line put over the others left each of them with the next one's place.
  @Test func whatStaysKeepsItsNameWhenSomethingComesOverIt() {
    let before = [rows("a"), .note(word("Below")), choices(["x"]), .button(lockButton)]
    let after = names([.note(word("Why"))] + before)
    #expect(Array(after.dropFirst()) == names(before) && Set(after).count == 5)
  }

  @Test func onePictureInPlaceOfAnotherIsAMovement() {
    let parts: [Part] = [.countdown(word("A"), until: .distantFuture), .listening(word("A"))]
    #expect(names([parts[0]]) != names([parts[1]]))
  }

  @Test func aTimeInASentenceChangesInItsPlace() {
    #expect(names([.words(word("In 5 minutes"))]) == names([.words(word("In 4 minutes"))]))
    #expect(names([rows("a"), rows("b")]) == names([rows("c"), rows("b")]))
  }

  /// "11:55 pm", "midnight" and "12:05 am" are one time to the sentence they're in.
  @Test func aTimeOfAnyFormIsTheSameTime() {
    let times = ["11:55\u{a0}pm", "midnight", "12:05\u{a0}am", "7\u{a0}am", "noon"]
    #expect(Set(times.map { names([.note(word("Lock at \($0)."))]) }).count == 1)
  }

  /// The first of two groups is done and gone. The second stays where it is.
  @Test func whatStandsUnderAHeadingBelongsToIt() {
    let second: [Part] = [.heading(word("B")), rows("b"), .note(word("Why"))]
    let first: [Part] = [.heading(word("A")), rows("a"), .note(word("Why"))]
    #expect(Array(names(first + second).suffix(3)) == names(second))
  }

  /// A heading comes over times that were there without one.
  @Test func whatHasAnIDKeepsItUnderAnyHeading() {
    func time(_ id: String) -> Part {
      .steppers([Stepper(id, word("A"), word("7:00 am"), less: word("-"), more: word("+"))])
    }
    let before = names([time("lock"), time("unlock")])
    let after = names([.heading(word("A")), time("lock"), time("unlock"), time("weekend")])
    #expect(Array(after[1...2]) == before && Set(after).count == 4)
  }

  @Test func eachNameIsUsedOnce() {
    let twice = names([.note(word("A")), .note(word("A")), rows("a"), rows("b"), rows("a")])
    #expect(Set(twice).count == 5)
  }

  @Test func onlyWhatComesGoesMovesOrTurnsIsAMovement() {
    let before = page(.list, parts: [.words(word("In 5 minutes")), rows("a", "b")])
    func moves(_ parts: [Part], main: PageButton? = nil) -> Bool {
      Movement.rearranges(before, page(.list, parts: parts, main: main))
    }
    #expect(!moves(before.parts) && !moves([.words(word("In 4 minutes")), rows("a", "b")]))
    #expect(moves([rows("a", "b")]) && moves([before.parts[0], rows("b", "a")]))
    #expect(moves(before.parts, main: lockButton) && moves(before.parts + [.note(word("Why"))]))
    // Another page moves by the rule for pages.
    #expect(!Movement.rearranges(before, page(.list, id: "other")))
  }

  @Test func whatAFingerMovedOrAPageThatGoesIsThereAtOnce() {
    let before = page(.list, parts: [rows("a", "b")])
    let after = page(.list, parts: [rows("b", "a")])
    #expect(PageInput.toggle("a", true).isSeenMoving([], from: before, to: before))
    #expect(!PageInput.move("a", to: 1).isSeenMoving([], from: before, to: after))
    // A number that's held changes ten times a second: a fade would never end. What moves still does.
    #expect(PageInput.step("a", 1).isSeenMoving([], from: before, to: before))
    #expect(!PageInput.step("a", 1).isSeenMoving([], from: before, to: before, held: true))
    #expect(PageInput.step("a", 1).isSeenMoving([], from: before, to: after, held: true))
    #expect(PageInput.toggle("a", true).isSeenMoving([], from: before, to: before, held: true))
    #expect(!PageInput.choose("a", "x").isSeenMoving([.go(.tonight)], from: before, to: after))
    // Typing stays under the finger, but a line that comes with it is seen to come.
    #expect(!PageInput.type("a", "x").isSeenMoving([], from: before, to: before))
    #expect(PageInput.type("a", "x").isSeenMoving([], from: before, to: after))
  }

  /// Any part at any place, a row out of its rows and the page's own button. After the lock nothing slides,
  /// and the rows lay over a button that was still fading.
  @Test func whatStaysWaitsForWhatLeaves() {
    let parts: [Part] = [
      .note(word("A")), rows("a", "b"), choices(["x"]),
      .undo(id: "u", word("U"), until: .distantFuture),
    ]
    for layout in [Page.Layout.home, .view, .list] {
      let before = page(layout, parts: parts, main: lockButton)
      var fewer = parts.indices.map { gone in
        page(layout, parts: parts.indices.filter { $0 != gone }.map { parts[$0] }, main: lockButton)
      }
      fewer.append(page(layout, parts: parts))
      fewer.append(page(layout, parts: [parts[0], rows("a")] + parts[2...], main: lockButton))
      for after in fewer {
        for slides in [true, false] {
          let rest = Movement.restMoves(before, after, slides: slides)
          #expect(rest?.from == StageNumbers.goes)
          let there = StageNumbers.goes + StageNumbers.onePicture
          #expect(rest?.to == (slides ? StageNumbers.rearranges : there))
        }
        // What comes waits by itself, and room is made for it meanwhile.
        #expect(Movement.restMoves(after, before, slides: true)?.from == 0)
        #expect(Movement.restMoves(after, before, slides: false) == nil)
      }
      #expect(Movement.restMoves(before, before, slides: false) == nil)
    }
  }

  @Test func nothingSlidesAfterTheLockOrWhereMovingIsTurnedOff() {
    #expect(MoveSettings().slides)
    for still in [
      MoveSettings(reduceMotion: true), MoveSettings(lowPower: true), MoveSettings(afterLock: true),
    ] {
      #expect(!still.slides)
    }
  }
}
