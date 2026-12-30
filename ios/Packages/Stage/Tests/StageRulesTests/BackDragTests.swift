import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite("A drag to the right goes back")
struct BackDragTests {
  @Test("Only from a page with an arrow or a cross")
  func leads() {
    #expect(BackDrag.leads(from: page(.list, wayOut: .back)))
    #expect(BackDrag.leads(from: page(.above, wayOut: .close)))
    #expect(!BackDrag.leads(from: page(.whole, wayOut: .anywhere(word("Tap anywhere to close")))))
    #expect(!BackDrag.leads(from: page(.home, tab: .tonight)))
  }

  @Test("A sloppy tap, a scroll and a drag to the left don't begin one")
  func begins() {
    #expect(BackDrag(across: 12, down: 3).begins)
    #expect(BackDrag(across: 12, down: -3).begins)
    #expect(!BackDrag(across: 4, down: 0).begins)
    #expect(!BackDrag(across: 5, down: 12).begins)
    #expect(!BackDrag(across: 9, down: 9).begins)
    #expect(!BackDrag(across: 9, down: -9).begins)
    #expect(!BackDrag(across: -14, down: 1).begins)
  }

  @Test("Far enough or quick enough leaves, on every phone", arguments: Phone.all)
  func leaves(_ phone: Phone) {
    let third = phone.width / 3
    #expect(BackDrag(across: third + 1, down: 20).leaves(width: phone.width))
    #expect(!BackDrag(across: third - 1, down: 20).leaves(width: phone.width))
    #expect(BackDrag(across: 70, down: 10, speed: 800).leaves(width: phone.width))
    #expect(!BackDrag(across: 30, down: 2, speed: 2_000).leaves(width: phone.width))
  }

  @Test("A finger that has turned back, or gone down the page, stays")
  func stays() {
    #expect(!BackDrag(across: 200, down: 0, speed: -300).leaves(width: 402))
    #expect(!BackDrag(across: 200, down: 260).leaves(width: 402))
  }

  @Test("The page follows the finger, and stays put with Reduce Motion, at night and in Low Power")
  func moved() {
    let drag = BackDrag(across: 90, down: 4)
    #expect(drag.moved(MoveSettings()) == 90)
    #expect(BackDrag(across: -20, down: 0).moved(MoveSettings()) == 0)
    #expect(drag.moved(MoveSettings(reduceMotion: true)) == 0)
    #expect(drag.moved(MoveSettings(afterLock: true)) == 0)
    #expect(drag.moved(MoveSettings(lowPower: true)) == 0)
  }

  @Test("Parts with drags of their own keep them")
  func keeps() {
    let strip = Part.windows(id: "w", [], chosen: nil, showing: .strip)
    let wheel = Part.timePicker(id: "t", name: word("Wake up"), value: TimeOfDay(7, 0))
    let field = Part.field(id: "f", value: "", prompt: word("Tasks"), spoken: false)
    let lock = Part.dragToLock(id: "l", before: word("Pull down"), past: word("Let go"))
    for part in [strip, wheel, field, lock] { #expect(part.keepsDrags) }
    for part in [choices(["A"]), .rows([]), .windows(id: "w", [], chosen: nil)] {
      #expect(!part.keepsDrags)
    }
  }

  @Test("A finger's tap is told from what a wheel, typing or iPhone sends")
  func touches() {
    #expect(PageInput.tap("a").isTouch && PageInput.toggle("a", true).isTouch)
    #expect(!PageInput.type("a", "b").isTouch && !PageInput.leftAlone.isTouch)
  }
}
