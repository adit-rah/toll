import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The pause (D67): a 60 s wait, then the block's shield lifts for 10 minutes on the clock (D31),
/// with D-3, D-4 and D-7 kept; each block's own (D136, `PausesPerBlockTests`). 17 Nov 2026 is a
/// Tuesday.
struct DoorTests {
  let config = TollConfig.defaults

  func left(_ s: DuskState, _ now: Date) -> Int {
    s.nightSupply.left(config.unlocks.max, now: now, calendar: london, config: config.lock)
  }

  /// Each block its own (D136, replacing D55's and D67's one pool): a pause in Study leaves the
  /// night's three.
  @Test func aPauseInStudyLeavesTheNightsAlone() {
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 10))
    _ = apply(.startDoor(), &s, date(2026, 11, 17, 10))
    run(&s, date(2026, 11, 17, 10, 1), .doorStart)
    run(&s, date(2026, 11, 17, 10, 11), .doorEnd)
    run(&s, date(2026, 11, 17, 23))
    #expect(left(s, date(2026, 11, 17, 23)) == 3)
    #expect(s.supply(BlockID("study")).spent == 1)
    let shield = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(shield.unlocksLeft == 3)
  }
}
