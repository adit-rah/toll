import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Tonight holds still while a lock is on (D155): the nebula drifts in the evening and stops from
/// the lock's start to its end, a pause included, and the nebula's own clock keeps it exactly
/// where it stopped.
struct TonightStillTests {
  let sleep = BlockID("sleep")

  func state(home: Bool = true) -> DuskState {
    var s = setUp(home: home)
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.gap = Gap()
    return s
  }

  func sky(_ s: inout DuskState, at now: Date) -> TonightSky {
    run(&s, now)
    return HomeSnapshot(state: s, log: [], now: now, calendar: london).sky
  }

  func moves(_ sky: TonightSky) -> Bool {
    TonightNebula.moves(sky: sky, dark: true, onScreen: true, reduceMotion: false, lowPower: false)
  }

  /// In the evening it drifts; from the lock's start it holds still; the morning after, it drifts.
  @Test func stillFromTheLocksStartToItsEnd() {
    var s = state()
    let evening = sky(&s, at: date(2026, 11, 17, 20))
    #expect(!evening.locked)
    #expect(moves(evening))
    let start = sky(&s, at: date(2026, 11, 17, 22, 30))
    #expect(start.locked)
    #expect(!moves(start))
    let late = sky(&s, at: date(2026, 11, 18, 3))
    #expect(late.locked)
    #expect(!moves(late))
    let morning = sky(&s, at: date(2026, 11, 18, 8, 10))
    #expect(!morning.locked)
    #expect(moves(morning))
  }

  /// A pause lifts the shield but not the night: the sky stays still through it.
  @Test func stillThroughAPause() {
    var s = state()
    _ = sky(&s, at: date(2026, 11, 17, 23, 40))
    var door = Door(waitEndsAt: date(2026, 11, 17, 23, 41))
    door.block = sleep
    door.openedAt = date(2026, 11, 17, 23, 41)
    door.expiresAt = date(2026, 11, 17, 23, 51)
    s.door = door
    let paused = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 23, 45), calendar: london)
    #expect(s.isPaused(sleep))
    #expect(paused.sky.locked)
    #expect(!moves(paused.sky))
  }

  /// Any lock: another block on by day holds it still too.
  @Test func anyBlockOn() {
    var s = state()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 10))
    let day = sky(&s, at: date(2026, 11, 17, 11))
    #expect(s.runtime.active[BlockID("study")] != nil)
    #expect(day.locked)
    #expect(!moves(day))
  }

  /// In the night's hours away from home nothing locks, so nothing holds it.
  @Test func awayLocksNothing() {
    var s = state(home: false)
    let away = sky(&s, at: date(2026, 11, 17, 23, 40))
    #expect(!away.locked)
  }

  /// Held still, the clock stands however much time passes; moving again, it goes on from where it
  /// stopped, so the clouds never jump.
  @Test func theClockHoldsAndGoesOn() {
    let t0 = date(2026, 11, 17, 20)
    var clock = TonightNebula.Clock()
    #expect(clock.seconds(at: t0) == 0)
    clock.set(moving: true, at: t0)
    #expect(clock.seconds(at: t0.addingTimeInterval(12)) == 12)
    clock.set(moving: false, at: t0.addingTimeInterval(12))
    let held = TonightNebula.drift(seconds: clock.seconds(at: t0.addingTimeInterval(12)), phase: 1)
    for later: TimeInterval in [60, 3600, 9 * 3600] {
      let at = TonightNebula.drift(
        seconds: clock.seconds(at: t0.addingTimeInterval(later)), phase: 1)
      #expect(at.x == held.x && at.y == held.y)
    }
    let back = t0.addingTimeInterval(9 * 3600)
    clock.set(moving: true, at: back)
    #expect(clock.seconds(at: back) == 12)
    #expect(clock.seconds(at: back.addingTimeInterval(3)) == 15)
    // Asked again while it already moves, it doesn't restart.
    clock.set(moving: true, at: back.addingTimeInterval(3))
    #expect(clock.seconds(at: back.addingTimeInterval(3)) == 15)
  }
}
