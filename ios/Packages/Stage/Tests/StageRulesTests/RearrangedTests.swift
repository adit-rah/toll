import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct RearrangedTests {
  private func names(_ parts: [Part]) -> [String] { Arrangement.joined(parts).names }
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
    #expect(!PageInput.choose("a", "x").isSeenMoving([.go(.tonight)], from: before, to: after))
    // Typing stays under the finger, but a line that comes with it is seen to come.
    #expect(!PageInput.type("a", "x").isSeenMoving([], from: before, to: before))
    #expect(PageInput.type("a", "x").isSeenMoving([], from: before, to: after))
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
