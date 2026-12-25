import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// #161, the founder's "yes, but not during the block": another block can be switched off outside
/// its hours and on at any time, inside them from its next start (B-3, B-4). The night has no
/// switch. Study runs 9 am – 5 pm on weekdays; 17 Nov 2026 is a Tuesday.
struct BlockSwitchTests {
  let study = BlockID("study")

  func state() -> DuskState {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 10, 12)
    state.trial.purchased = true
    state.blocks.append(
      Block(
        id: study, name: "Study", kind: .study, place: nil,
        schedule: WeeklySchedule(rules: [
          .init(days: Weekday.weekdays, window: TimeWindow(start: time(9), end: time(17)))
        ]), apps: Data([1]), appCount: 2))
    return state
  }

  /// Blocks says it with a shape as well as a word: off is its own state.
  @Test func anOffBlocksRowSaysOff() {
    var s = state()
    s.blocks[1].isOn = false
    let row = BlocksSnapshot(state: s, now: date(2026, 11, 17, 10), calendar: london).others[0]
    #expect(row.state == .off)
    #expect(row.stateText == Copy.Home.off)
  }
}
