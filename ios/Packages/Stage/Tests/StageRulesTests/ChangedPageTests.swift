import Foundation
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
