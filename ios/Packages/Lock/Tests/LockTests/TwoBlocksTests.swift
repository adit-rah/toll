import Foundation
import Testing

@testable import Lock

/// An app on two blocks that are both on (D142): the block screen names them and offers no pause,
/// its button asks for none, and the editor says where the overlap is made. 17 Nov 2026 is a
/// Tuesday.
struct TwoBlocksTests {
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  /// The night (10:30 pm to 7:00 am) and Late (10 pm to 11:30 pm, anywhere), both on at 11 pm.
  func overlapping() -> SavedLock {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3])))
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  /// A block whose end has passed, still in the state the morning's wakes missed (D130), doesn't
  /// lock anything.
  @Test func aBlockPastItsEndDoesntCount() {
    let s = overlapping()
    let now = date(2026, 11, 17, 23, 45)
    #expect(s.blocksLocking(naming: [sleep, late], now: now).map(\.id) == [sleep])
    #expect(PauseAsk(state: s, naming: [sleep, late], now: now) == .block(sleep))
  }

  /// ShieldAction's button: none asked for an app on both, so no pause is spent on it.
  @Test func theButtonAsksForNoneOnBoth() {
    let s = overlapping()
    let now = date(2026, 11, 17, 23)
    #expect(PauseAsk(state: s, naming: [sleep, late], now: now) == .lockedByMore)
    #expect(PauseAsk(state: s, naming: [late], now: now) == .block(late))
    #expect(PauseAsk(state: s, naming: [], now: now) == .block(sleep))
    #expect(PauseAsk(state: nil as SavedLock?, naming: [], now: now) == .block(nil))
  }

  /// A block that has started but whose wake hasn't run: the button decides on the state as a
  /// reconcile now would leave it.
  @Test func theButtonSeesABlockItsWakeHasntReached() {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3])))
    run(&s, date(2026, 11, 17, 22, 20))
    let now = date(2026, 11, 17, 22, 40)
    #expect(PauseAsk(state: s, naming: [late, sleep], now: now) == .block(late))
    let fresh = s.reconciled(clock: CoordinatorTests.FixedClock(now: now))
    #expect(PauseAsk(state: fresh, naming: [late, sleep], now: now) == .lockedByMore)
    #expect(s.runtime.active[sleep] == nil)
  }

  /// A refused tap is logged apart and counts neither as a stop nor as a pause asked for.
  @Test func aRefusedTapIsntAPauseAsked() throws {
    let on = [sleep]
    func line(_ at: Date, _ cause: ReconcileCause, _ active: [BlockID]) -> Transition {
      Transition(
        at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
        inWindow: true, entitled: true, active: active, screenTime: true)
    }
    let log = [
      line(date(2026, 11, 16, 22, 30), .windowStart, on),
      line(date(2026, 11, 16, 23), .doorRefused, on),
      line(date(2026, 11, 16, 23, 5), .doorAsked, on),
      line(date(2026, 11, 17, 7), .windowEnd, []),
    ]
    let night = try #require(
      LockNight.ended(
        log: log, sleep: sleepBlock(), since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 9), calendar: london
      ).first)
    #expect(night.doorAsks == 1 && night.stops == 0)
  }

  // MARK: The shield inside the file's lock (#244)

  /// A store that writes down, in order, its change, its write, the shield and its lock's end.
  final class Locked: StatePort, ShieldPort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var state = SavedLock()
    var steps: [String] = []
    var access = StateAccess.saved

    func load() -> SavedLock { state }
    func update<T>(
      _ body: (inout SavedLock, StateAccess) -> T, written: (T, StateAccess) -> Void
    ) -> Stored<T>? {
      var draft = state
      let value = body(&draft, access)
      steps.append("change")
      if access == .saved {
        state = draft
        steps.append("write")
      }
      written(value, access)
      steps.append("unlock")
      return Stored(value: value, access: access)
    }
    func apply(_ plan: ShieldPlan) { steps.append("shield") }
  }

  /// Stores go by a block's place, so a plan applied after another process's newer one could leave
  /// a block's apps in no store: the shield is set after the write, before the lock is let go, so
  /// a block screen reading the file as it lies already sees what the shield shows.
  @Test func theShieldIsSetAfterTheWriteInsideTheLock() {
    let locked = Locked()
    locked.state = overlapping()
    let fakes = CoordinatorTests.Fakes()
    let coordinator = Coordinator(store: locked, shield: locked, schedule: fakes, log: fakes)
    coordinator.run(.foreground, clock: CoordinatorTests.FixedClock(now: date(2026, 11, 17, 23)))
    #expect(locked.steps == ["change", "write", "shield", "unlock"])
    // Read only: nothing written, and the shield still follows the state as read.
    locked.steps = []
    locked.access = .readOnly
    coordinator.run(.blockScreen, clock: CoordinatorTests.FixedClock(now: date(2026, 11, 18, 8)))
    #expect(locked.steps == ["change", "shield", "unlock"])
  }
}
