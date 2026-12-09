import Foundation
import Testing

@testable import TollCore

/// B-4 with Dusk closed (D130): a shield never outlives its night, though the morning's wakes come
/// before the first unlock, while the phone is off, or not at all.
struct NightEndTests {
  typealias Fakes = CoordinatorTests.Fakes
  typealias FixedClock = CoordinatorTests.FixedClock

  /// The state file before the first unlock after a restart: there, but it can't be opened.
  struct Unreadable: StatePort {
    func load() -> DuskState { DuskState() }
    func update<T>(
      _ body: (inout DuskState, StateAccess) -> T, written: (T, StateAccess) -> Void
    ) -> Stored<T>? { nil }
  }

  func make(registered: [TimeWindow]?) -> (Coordinator, Fakes) {
    let fakes = Fakes()
    fakes.registered = registered
    return (Coordinator(store: Unreadable(), shield: fakes, schedule: fakes, log: fakes), fakes)
  }

  @Test func aWakeAfterTheEndThatCantReadLiftsTheShield() {
    for cause in [ReconcileCause.windowEnd, .sweepStart, .sweepEnd] {
      let (coordinator, fakes) = make(registered: [usual])
      let outcome = coordinator.run(cause, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
      #expect(fakes.shields == [.off])
      #expect(outcome.access == nil)
      #expect(fakes.lines.isEmpty && fakes.windows.isEmpty)
    }
  }

  @Test func anotherWindowStillOnKeepsTheShield() {
    let study = TimeWindow(start: time(9), end: time(17))
    let (coordinator, fakes) = make(registered: [usual, study])
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 9, 30)))
    #expect(fakes.shields.isEmpty)
  }

  /// A night still on when another block's window ends in it keeps its shield.
  @Test func anEndInsideTheNightKeepsTheShield() {
    let (coordinator, fakes) = make(registered: [usual, TimeWindow(start: time(18), end: time(23))])
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 17, 23)))
    #expect(fakes.shields.isEmpty)
  }

  /// Known to be none (the file says so): nothing holds now, so it lifts.
  @Test func noWindowsAtAllLifts() {
    let (coordinator, fakes) = make(registered: [])
    coordinator.run(.sweepStart, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(fakes.shields == [.off])
  }

  /// Neither the names nor the file read: the shield is one store for every block, so it stays.
  @Test func windowsUnknownNeverLift() {
    for cause in [ReconcileCause.windowEnd, .sweepStart, .sweepEnd, .weekTurn] {
      let (coordinator, fakes) = make(registered: nil)
      coordinator.run(cause, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
      #expect(fakes.shields.isEmpty)
    }
  }

  /// The review's case: Sleep 10 pm to 7 am at home and an Evening block 7 pm to 12:30 am, whose
  /// sweep ends at 2:31; an update restarts the phone at 2:00. Evening's last wake, before the
  /// first unlock, keeps the night's shield whether the windows are read or unknown.
  @Test func anEveningBlockEndingInsideTheNightKeepsItsShield() {
    let sleep = TimeWindow(start: time(22), end: time(7))
    let evening = TimeWindow(start: time(19), end: time(0, 30))
    #expect(NightEnd.sweep(after: evening).end == time(2, 31))
    for registered in [[sleep, evening], nil] {
      let (coordinator, fakes) = make(registered: registered)
      coordinator.run(.sweepEnd, clock: FixedClock(now: date(2026, 11, 18, 2, 31)))
      #expect(fakes.shields.isEmpty)
    }
  }

  /// iOS may hand a 105-minute warning back as 1 hour 45: the same, so nothing is started again.
  @Test func scheduleTimesCompareAsMinutes() {
    #expect(
      NightEnd.minutes(DateComponents(minute: 105))
        == NightEnd.minutes(DateComponents(hour: 1, minute: 45)))
    #expect(
      NightEnd.minutes(DateComponents(hour: 7, minute: 1))
        == NightEnd.minutes(DateComponents(calendar: london, hour: 7, minute: 1, second: 0)))
    #expect(NightEnd.minutes(DateComponents(minute: 105)) != NightEnd.minutes(nil))
    #expect(NightEnd.minutes(DateComponents()) == nil)
  }

  /// Written beside the state without data protection, read whole or not at all.
  @Test func theWindowsFileRoundTrips() throws {
    let url = FileManager.default.temporaryDirectory.appending(
      path: "windows-\(UUID().uuidString).json")
    let file = WindowsFile(url: url)
    #expect(file.read() == nil)
    file.write([usual, TimeWindow(start: time(9), end: time(17))])
    #expect(file.read() == [usual, TimeWindow(start: time(9), end: time(17))])
    file.write([])
    #expect(file.read() == [])
    try Data(#"{"windows":[{"start":{"hour":22,"minute":0}}]}"#.utf8).write(to: url)
    #expect(file.read() == nil)
    try Data("not json".utf8).write(to: url)
    #expect(file.read() == nil)
  }

  /// Only wakes that come after an end: a start, a pause or the app don't lift what they can't read.
  @Test func otherWakesThatCantReadChangeNothing() {
    for cause in [ReconcileCause.windowStart, .doorStart, .doorEnd, .launch, .arrived] {
      let (coordinator, fakes) = make(registered: [])
      coordinator.run(cause, clock: FixedClock(now: date(2026, 11, 18, 10)))
      #expect(fakes.shields.isEmpty)
    }
  }

  /// The noon wake is the last chance after a morning whose wakes were all missed.
  @Test func theNoonWakeLiftsWhatTheMorningMissed() {
    let (coordinator, fakes) = make(registered: [usual])
    coordinator.run(.weekTurn, clock: FixedClock(now: date(2026, 11, 18, 12, 1)))
    #expect(fakes.shields == [.off])
    let (atWork, held) = make(registered: [usual, TimeWindow(start: time(9), end: time(17))])
    atWork.run(.weekTurn, clock: FixedClock(now: date(2026, 11, 18, 12, 1)))
    #expect(held.shields.isEmpty)
  }

  @Test func theSweepWakesThreeTimes() {
    let sweep = NightEnd.sweep(after: usual)
    #expect(sweep.start == time(7, 1))
    #expect(sweep.end == time(9, 1))
    // The warning comes where the sweep used to end; the end two hours after its start.
    #expect(sweep.end.adding(minutes: -sweep.warningMinutes) == time(7, 16))
    // DeviceActivity refuses intervals under 15 minutes.
    #expect(TimeWindow(start: sweep.start, end: sweep.end).isValid)
    #expect(sweep.warningMinutes >= TimeWindow.minimumMinutes)
    #expect(sweep.warningMinutes < TollConfig.defaults.sweep.minutes)
  }

  @Test func theSweepAfterANightCrossingMidnight() {
    let sweep = NightEnd.sweep(after: TimeWindow(start: time(9), end: time(23, 30)))
    #expect(sweep.start == time(23, 31))
    #expect(sweep.end == time(1, 31))
  }

  /// The block screen never claims a time gone by: a shield the morning's wakes missed reads
  /// "Locked" and "This app is locked.", with the pauses (D127, D130).
  @Test func theBlockScreenAfterTheEndIsNeutral() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    // No wake since: the state still says the night is on, but its end has passed.
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london)
    #expect(text.title == "Locked")
    #expect(text.subtitle == "This app is locked. 3 of 3 pauses left this week.")
    #expect(text.unlocksMax == 3)
    let site = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london, site: true)
    #expect(site.subtitle == "This site is locked. 3 of 3 pauses left this week.")
  }

  /// A restart at 6:55 with wake at 7:00 and the first unlock at 7:30: the wakes before the unlock
  /// lift the shield, and the first that can read agrees.
  @Test func aRestartAcrossTheMorningEndsOff() {
    let (before, fakes) = make(registered: [usual])
    before.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7)))
    #expect(fakes.shields == [.off])
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    run(
      &s, date(2026, 11, 18, 7, 30), .sweepEnd,
      monotonic: boot(date(2026, 11, 18, 7, 30), id: "next"))
    #expect(!s.isBlocking)
  }
}
