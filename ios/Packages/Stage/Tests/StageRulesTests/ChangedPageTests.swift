import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct ChangedPageTests {
  private func button(_ id: String, _ label: String) -> PageButton {
    PageButton(id, word(label), .outline)
  }

  private func changed(_ before: [PageButton], _ after: [PageButton]) -> Set<String> {
    let was = Controls(page(.home, others: before))
    return Controls(page(.home, others: after)).changed(since: was)
  }

  @Test func onlyWhatIsNewOrMovedHasSlid() {
    let lock = button("lock", "Lock apps now")
    let open = button("open", "Unlock")
    #expect(changed([lock], [lock]) == [])
    #expect(changed([lock], [open]) == ["open"])
    // The same button in the same place, whatever it says.
    #expect(changed([lock], [button("lock", "Lock")]) == [])
    // Added above, the lowest stays where it was.
    #expect(changed([lock], [open, lock]) == ["open"])
    #expect(changed([lock], [lock, open]) == ["lock", "open"])
  }

  /// Tonight's list hangs from the bottom, so a line added over it moves nothing. Other lists move down.
  @Test func aLineAddedAboveMovesOnlyWhatHangsFromTheTop() {
    let rows = Part.rows([Row("a", word("A")), Row("b", word("B"))])
    for (layout, slid) in [(Page.Layout.home, Set<String>()), (.list, ["a", "b"])] {
      let after = Controls(page(layout, parts: [.note(word("Why")), rows]))
      #expect(after.changed(since: Controls(page(layout, parts: [rows]))) == slid)
    }
  }

  /// A friend's window that slid under the finger was opened, and one that came popped in.
  @Test func picturesToTapAreControlsToo() {
    let friend = FriendWindow(
      look: WindowLook(window: WindowID(rawValue: "a"), shape: .plain, frame: .night), hour: .day,
      lightIsOn: false)
    let tiles = (0..<2).map { _ in
      FriendTile(id: UUID(), window: friend, name: word("A"), detail: nil)
    }
    let windows = ["a", "b"].map { WindowChoice(WindowID(rawValue: $0), word($0)) }
    let colors = WindowLook.Frame.allCases.prefix(2).map { FrameColor($0, word("A")) }
    let hold = PageButton("hold", word("Share"))
    let grown: [(Part, Part, String)] = [
      (.friendWindows([tiles[0]]), .friendWindows(tiles), tiles[1].id.uuidString),
      (
        .windows(id: "w", [windows[0]], chosen: nil), .windows(id: "w", windows, chosen: nil),
        "w/b"
      ),
      (
        .frameColors(id: "c", [colors[0]], chosen: colors[0].frame),
        .frameColors(id: "c", colors, chosen: colors[0].frame), "c/\(colors[1].frame.rawValue)"
      ),
      (.framed([friend]), .framed([friend], hold: hold), "hold"),
    ]
    for (before, after, id) in grown {
      let (before, after) = (page(.list, parts: [before]), page(.list, parts: [after]))
      #expect(Controls(after).changed(since: Controls(before)) == [id])
      #expect(Movement.rearranges(before, after))
    }
  }

  @Test func urgentIsAlwaysHeardOnceItWasThere() {
    let urgent = button("urgent", "It’s urgent")
    let other = button("other", "Keep them locked")
    #expect(changed([urgent], [urgent, other]) == ["other"])
    #expect(changed([other], [urgent]) == ["urgent"])
  }

  @Test func anotherPageIsHeldWholeAndNotHere() {
    let was = Controls(page(.home, id: "a", others: [button("x", "X")]))
    #expect(Controls(page(.home, id: "b", others: [button("y", "Y")])).changed(since: was) == [])
  }

  @Test func everythingButOpeningAPageIsDoneAfterSomeoneLeaves() {
    #expect(PageStep.go(PageID("a")).onlyShows && PageStep.back.onlyShows)
    #expect(!PageStep.text("988").onlyShows && !PageStep.send(.lock(.unlock(.urgent))).onlyShows)
  }

  @Test func aWheelStopsAtTheNearerLimitAlsoPastMidnight() {
    let limits = TimeLimits(TimeOfDay(22), TimeOfDay(2))
    #expect(limits.nearest(TimeOfDay(23, 30)) == TimeOfDay(23, 30))
    #expect(limits.nearest(TimeOfDay(1)) == TimeOfDay(1))
    #expect(limits.nearest(TimeOfDay(21)) == TimeOfDay(22))
    #expect(limits.nearest(TimeOfDay(4)) == TimeOfDay(2))
  }

  @Test func halfPastTwoIsHalfPastTwoOnAWheel() {
    for time in [TimeOfDay(2, 30), TimeOfDay(0), TimeOfDay(23, 59)] {
      #expect(WheelTime.time(WheelTime.date(time)) == time)
    }
  }
}
