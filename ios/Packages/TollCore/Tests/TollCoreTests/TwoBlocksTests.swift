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
    ShieldText(
      state: s, block: s.shownBlock(naming: naming),
      locking: s.blocksLocking(naming: naming, now: now), now: now, calendar: london, site: site)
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

  // MARK: The editor's note

  func weekly(_ days: Set<Weekday>, _ start: ClockTime, _ end: ClockTime) -> WeeklySchedule {
    WeeklySchedule(rules: [.init(days: days, window: TimeWindow(start: start, end: end))])
  }

  @Test func hoursOverlapAcrossDaysAndTheWeek() {
    let night = WeeklySchedule.everyDay(usual)
    #expect(BlockOverlap.overlap(night, .everyDay(TimeWindow(start: time(22), end: time(23)))))
    #expect(!BlockOverlap.overlap(night, weekly(Weekday.weekdays, time(9), time(17))))
    // Touching isn't overlapping: one ends as the other starts.
    #expect(!BlockOverlap.overlap(night, .everyDay(TimeWindow(start: time(7), end: time(9)))))
    #expect(
      !BlockOverlap.overlap(
        weekly([.saturday], time(9), time(17)), weekly(Weekday.weekdays, time(9), time(17))))
    // Sunday's late block runs into Monday's early one.
    #expect(
      BlockOverlap.overlap(
        weekly([.sunday], time(23), time(1)), weekly([.monday], time(0, 30), time(2))))
    #expect(
      !BlockOverlap.overlap(
        weekly([.sunday], time(23), time(1)), weekly([.tuesday], time(0, 30), time(2))))
  }

  /// The night's hours are its lock's: the minutes before sleep count.
  @Test func theNightsLeadCounts() {
    var s = setUp()
    let evening = Block(
      id: BlockID("evening"), name: "Evening", kind: .other, place: nil,
      schedule: .everyDay(TimeWindow(start: time(21), end: time(22))), apps: Data([3]))
    s.blocks.append(evening)
    #expect(BlockOverlap.others(evening, in: s).isEmpty)
    s.gap.minutes = 45
    #expect(BlockOverlap.others(evening, in: s).map(\.id) == [sleep])
    #expect(BlockOverlap.others(s.blocks[0], in: s).map(\.id) == [evening.id])
  }

  /// Blocks as they'd be saved: off ones and held deletes don't count; held edits do.
  @Test func othersAreOnAsTheyWouldBeSaved() {
    var s = overlapping()
    var draft = s.blocks[1]
    #expect(BlockOverlap.others(draft, in: s).map(\.id) == [sleep])
    draft.isOn = false
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    draft.isOn = true
    s.pending[sleep] = .delete
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    var moved = s.blocks[0]
    moved.schedule = .everyDay(TimeWindow(start: time(0), end: time(8)))
    s.pending[sleep] = .save(moved)
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    var other = s.blocks[1]
    other.id = BlockID("other")
    other.isOn = false
    s.blocks.append(other)
    #expect(BlockOverlap.others(s.blocks[0], in: s).map(\.id) == [late])
  }

  // MARK: The shield inside the file's lock (#244)

  /// A store that says whether its update is running when the shield is applied.
  final class Locked: StatePort, ShieldPort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var state = DuskState()
    var inside = false
    var appliedInside: [Bool] = []

    func load() -> DuskState { state }
    func update<T>(_ body: (inout DuskState, StateAccess) -> T) -> Stored<T>? {
      inside = true
      defer { inside = false }
      let value = body(&state, .saved)
      return Stored(value: value, access: .saved)
    }
    func apply(_ plan: ShieldPlan) { appliedInside.append(inside) }
  }

  /// Stores go by a block's place, so a plan applied after another process's newer one could leave
  /// a block's apps in no store: the shield is set before the lock is let go.
  @Test func theShieldIsSetInsideTheUpdate() {
    let locked = Locked()
    locked.state = overlapping()
    let fakes = CoordinatorTests.Fakes()
    let coordinator = Coordinator(store: locked, shield: locked, schedule: fakes, log: fakes)
    coordinator.run(.foreground, clock: CoordinatorTests.FixedClock(now: date(2026, 11, 17, 23)))
    coordinator.run(.blockScreen, clock: CoordinatorTests.FixedClock(now: date(2026, 11, 18, 8)))
    #expect(locked.appliedInside == [true, true])
  }

  @Test func theNoteNamesTheBlocksTheNightLast() throws {
    let s = overlapping()
    let night = try #require(s.sleepBlock)
    let lateBlock = try #require(s.block(late))
    #expect(BlockOverlap.note(shared: 0, on: [night]) == nil)
    #expect(BlockOverlap.note(shared: 2, on: []) == nil)
    #expect(
      BlockOverlap.note(shared: 2, on: [night])
        == "2 of the apps you chose are also on your night. A pause can't open them while both are on."
    )
    #expect(
      BlockOverlap.note(shared: 1, on: [lateBlock])
        == "1 of the apps you chose is also on Late. A pause can't open it while both are on.")
    #expect(
      BlockOverlap.note(shared: 3, on: [night, lateBlock])
        == "3 of the apps you chose are also on Late and your night. A pause can't open them while more than one is on."
    )
  }
}
