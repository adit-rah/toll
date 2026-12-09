import Foundation
import Testing

@testable import TollCore

/// An app on two blocks that are both on (D142): the block screen names them and offers no pause,
/// its button asks for none, and the editor says where the overlap is made. 17 Nov 2026 is a
/// Tuesday.
struct TwoBlocksTests {
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  /// The night (10:30 pm to 7:00 am) and Late (10 pm to 11:30 pm, anywhere), both on at 11 pm.
  func overlapping() -> DuskState {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3])))
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  func text(_ s: DuskState, naming: [BlockID], at now: Date, site: Bool = false) -> ShieldText {
    ShieldText(state: s, naming: naming, now: now, calendar: london, site: site)
  }

  @Test func anAppOnBothSaysSoAndOffersNoPause() {
    let s = overlapping()
    let now = date(2026, 11, 17, 23)
    #expect(s.blocksLocking(naming: [sleep, late], now: now).map(\.id) == [sleep, late])
    let both = text(s, naming: [sleep, late], at: now)
    #expect(both.subtitle == "Late and your night both lock this app, so a pause can't open it.")
    #expect(!both.offersDoor)
    #expect(both.unlocksMax == 0 && both.unlocksLeft == 0)
    #expect(both.kind == .sleep)
    #expect(both.title.hasPrefix("Locked until 7"))
    let site = text(s, naming: [sleep, late], at: now, site: true)
    #expect(site.subtitle == "Late and your night both lock this site, so a pause can't open it.")
    // An app on one of them reads as before.
    let one = text(s, naming: [late], at: now)
    #expect(one.subtitle == "This app is locked during Late. 3 of 3 pauses left this week.")
    #expect(one.offersDoor)
  }

  /// Two day blocks: the title holds until the later end, the names in the blocks' order.
  @Test func theTitleIsTheLastEnd() {
    var s = setUp(home: false)
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    s.blocks.append(
      Block(
        id: BlockID("gym"), name: "Gym", kind: .gym, place: nil,
        schedule: .everyDay(TimeWindow(start: time(16), end: time(18))), apps: Data([4])))
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    let now = date(2026, 11, 17, 16, 30)
    run(&s, now)
    let both = text(s, naming: [BlockID("study"), BlockID("gym")], at: now)
    #expect(both.subtitle == "Study and Gym both lock this app, so a pause can't open it.")
    #expect(both.title.hasPrefix("Locked until 6"))
    #expect(both.kind == .study)
  }

  @Test func threeBlocksAllLockIt() {
    #expect(
      Copy.Shield.lockedByMore(["Study", "Gym", Copy.Shield.yourNight], site: false)
        == "Study, Gym and your night all lock this app, so a pause can't open it.")
    #expect(Copy.list(["Study"]) == "Study")
    #expect(Copy.list([]) == "")
  }

  /// A paused block isn't locking: the other's screen offers its own pause, as before (D136).
  @Test func aPausedBlockDoesntCount() {
    var s = overlapping()
    #expect(apply(.startDoor(late), &s, date(2026, 11, 17, 23)) == nil)
    let now = date(2026, 11, 17, 23, 2)
    run(&s, now, .doorStart)
    #expect(s.blocksLocking(naming: [sleep, late], now: now).map(\.id) == [sleep])
    let night = text(s, naming: [sleep, late], at: now)
    #expect(night.subtitle == "This app is locked for the night. 3 of 3 pauses left this week.")
    #expect(PauseAsk(state: s, naming: [sleep, late], now: now) == .block(sleep))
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
    #expect(PauseAsk(state: nil, naming: [], now: now) == .block(nil))
  }

  /// A wall clock and a monotonic one apart: the phone's clock set forward.
  struct SetForward: TollClock {
    var now: Date
    var real: Date
    var monotonic: MonotonicInstant? { boot(real) }
    var timeZone: TimeZone { london.timeZone }
  }

  /// The clock set forward past Late's end (D12): Late still locks by the time the reconcile runs
  /// by, so its shield stays and the screen and the button count it, rather than the button asking
  /// for the night while Late's shield is up.
  @Test func aClockSetForwardDoesntEndABlockHere() {
    let s = overlapping()
    let clock = SetForward(now: date(2026, 11, 17, 23, 45), real: date(2026, 11, 17, 23, 10))
    let now = s.lockTime(clock: clock)
    #expect(now == date(2026, 11, 17, 23, 10))
    #expect(s.blocksLocking(naming: [sleep, late], now: clock.now).map(\.id) == [sleep])
    #expect(s.blocksLocking(naming: [sleep, late], now: now).map(\.id) == [sleep, late])
    let fresh = s.reconciled(clock: clock)
    #expect(fresh.runtime.active[late] != nil)
    #expect(
      PauseAsk(state: fresh, naming: [sleep, late], now: fresh.lockTime(clock: clock))
        == .lockedByMore)
    #expect(text(s, naming: [sleep, late], at: now).subtitle.hasPrefix("Late and your night"))
    // Nothing on: the wall clock decides, as a reconcile does.
    #expect(DuskState().lockTime(clock: clock) == clock.now)
  }

  /// One block locking, another in the state past its end: the screen and the button name the one
  /// locking, not the first named.
  @Test func theOneLockingIsShownNotOnePastItsEnd() {
    var s = setUp(home: false)
    s.places.append(libraryPlace)
    let early = Block(
      id: BlockID("early"), name: "Early", kind: .other, place: nil,
      schedule: .everyDay(TimeWindow(start: time(9), end: time(10, 30))), apps: Data([5]))
    s.blocks.append(early)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 10))
    let now = date(2026, 11, 17, 10, 45)
    let naming = [early.id, BlockID("study")]
    #expect(s.shownBlock(naming: naming)?.id == early.id)
    #expect(s.shieldBlock(naming: naming, now: now)?.id == BlockID("study"))
    #expect(PauseAsk(state: s, naming: naming, now: now) == .block(BlockID("study")))
    let shown = text(s, naming: naming, at: now)
    #expect(shown.subtitle == "This app is locked during Study. 3 of 3 pauses left this week.")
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
      NightFacts.ended(
        log: log, sleep: sleepBlock(), since: date(2026, 11, 16, 12),
        now: date(2026, 11, 17, 9), calendar: london
      ).first)
    #expect(night.doorAsks == 1 && night.stops == 0)
  }

  // MARK: The shield inside the file's lock (#244)

  /// A store that writes down, in order, its change, its write, the shield and its lock's end.
  final class Locked: StatePort, ShieldPort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var state = DuskState()
    var steps: [String] = []
    var access = StateAccess.saved

    func load() -> DuskState { state }
    func update<T>(
      _ body: (inout DuskState, StateAccess) -> T, written: (T, StateAccess) -> Void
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
