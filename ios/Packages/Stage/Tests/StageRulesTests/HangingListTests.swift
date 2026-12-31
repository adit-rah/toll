import Pages
import Promises
import Testing

@testable import StageRules

/// Tonight's list hangs from the bottom, so when it gets shorter the row over the buttons is the one
/// that stays. A tap is only turned away on a row that did move under the finger.
@Suite struct HangingListTests {
  private func tonight(_ rows: [String]) -> Controls {
    let list = Part.rows(rows.map { Row($0, word($0)) })
    return Controls(page(.home, id: "tonight", parts: [list], tab: .tonight))
  }

  /// 11:00 pm: the reminder's time has come and it leaves. The lock's own two lines stand still.
  @Test func aRowThatStoodStillStillHearsATap() {
    let changed = tonight(["lock", "unlock"]).changed(
      since: tonight(["reminder", "lock", "unlock"]))
    #expect(changed == [])
  }

  /// The last thing leaves, and what stood over it comes down a row, under the finger.
  @Test func aRowThatCameDownIsKnownToHaveMoved() {
    let changed = tonight(["tasks"]).changed(since: tonight(["tasks", "freeTime"]))
    #expect(changed == ["tasks"])
  }
}
