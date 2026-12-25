import Foundation
import Testing

@testable import Lock

/// Each block's own pauses (D136): its own supply, count, wait and minutes, and a pause lifts only
/// its block's shield. Overlapping blocks where only one is paused. 17 Nov 2026 is a Tuesday.
struct PausesPerBlockTests {
  let config = LockConfig.defaults
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  /// The night and Late (10 pm to 11:30 pm, anywhere, apps 3), both on at 11 pm.
  func overlapping(apps: Data = Data([3])) -> SavedLock {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: apps))
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  func paused(_ s: inout SavedLock, _ block: BlockID, at now: Date) {
    #expect(apply(.startDoor(block), &s, now) == nil)
    run(&s, now.addingTimeInterval(60), .doorStart)
  }

  func left(_ s: SavedLock, _ id: BlockID, _ now: Date) -> Int {
    s.block(id).map { s.pausesLeft($0, now: now, calendar: london, config: config) } ?? -1
  }

  /// An app both blocks hold stays blocked while only one of them is paused.
  @Test func anAppInBothStaysBlocked() {
    var s = overlapping(apps: Data([1]))
    paused(&s, late, at: date(2026, 11, 17, 23))
    #expect(run(&s, date(2026, 11, 17, 23, 2)).shield.selections == [Data([1])])
    var night = overlapping(apps: Data([1]))
    paused(&night, sleep, at: date(2026, 11, 17, 23))
    #expect(run(&night, date(2026, 11, 17, 23, 2)).shield.selections == [Data([1])])
  }

  /// Late's end closes Late's pause; the night, never paused, stays on.
  @Test func aPauseEndsWithItsOwnBlock() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23, 25))
    let effects = run(&s, date(2026, 11, 17, 23, 30), .windowEnd)
    #expect(s.door == nil)
    #expect(s.runtime.active[sleep] != nil)
    #expect(effects.shield.stores == [Data([1]), nil])
    #expect(effects.door == .stop)
  }

  @Test func lockAgainReturnsThePauseToItsBlock() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23))
    #expect(apply(.lockDoor, &s, date(2026, 11, 17, 23, 2)) == nil)
    let effects = run(&s, date(2026, 11, 17, 23, 2), .doorLocked)
    #expect(left(s, late, date(2026, 11, 17, 23, 2)) == 3)
    #expect(s.supply(late).used == 0)
    #expect(effects.shield.stores == [Data([1]), Data([3])])
  }

  /// B-3: a change to the count while the block is on waits for its end, loosening included.
  @Test func aChangeWhileOnWaitsForTheEnd() {
    var s = overlapping()
    s.blocks[0].pauses.weekly = 0
    var more = s.blocks[0]
    more.pauses.weekly = 5
    #expect(apply(.saveBlock(more), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.sleepBlock?.pauses.weekly == 0)
    #expect(apply(.startDoor(sleep), &s, date(2026, 11, 17, 23)) == .door(.noPauses))
    run(&s, date(2026, 11, 18, 7, 1), .sweepStart)
    #expect(s.sleepBlock?.pauses.weekly == 5)
  }

  /// The block screen shows the block whose shield is up: not one that's paused, the night first.
  @Test func theBlockScreenNamesTheBlockStillUp() {
    var s = overlapping(apps: Data([1]))
    #expect(s.shownBlock(naming: [sleep, late])?.id == sleep)
    paused(&s, sleep, at: date(2026, 11, 17, 23))
    #expect(s.shownBlock(naming: [sleep, late])?.id == late)
    #expect(s.shownBlock(naming: [])?.id == late)
  }
}
