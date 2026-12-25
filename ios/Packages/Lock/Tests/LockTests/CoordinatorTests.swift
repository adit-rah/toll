import Foundation
import Testing

@testable import Lock

/// The coordinator runs commands and reconcile in one write and hands each effect to its port.
struct CoordinatorTests {
  final class Fakes: ShieldPort, SchedulePort, LogPort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var shields: [ShieldPlan] = []
    var windows: [[TimeWindow]] = []
    var doors: [String] = []
    var turns: [TimeWindow?] = []
    var holds: [Date?] = []
    var lines: [Transition] = []
    var failWindows = false
    /// The windows DeviceActivity names, for a wake that can't read the state; nil when it lists
    /// no activity.
    var registered: [TimeWindow]? = []
    /// What `windows.json` holds: each `keep`, or what a test puts there; nil when unreadable.
    var file: WeeklySchedule?
    var kept: [WeeklySchedule] = []
    /// The hold kept with the hours (D148).
    var heldFile: Date?

    func apply(_ plan: ShieldPlan) { shields.append(plan) }
    func keep(hours: WeeklySchedule, hold: Date?) {
      kept.append(hours)
      file = hours
      heldFile = hold
    }
    /// As the adapter decides, from the names and the file (D149).
    func registeredHours() -> WeeklySchedule? { .registered(names: registered, file: file) }
    func monitor(windows: [TimeWindow]) throws {
      if failWindows { throw CancellationError() }
      self.windows.append(windows)
    }
    func startDoor(_ door: Door, config: LockConfig) throws { doors.append("start") }
    func stopDoor() { doors.append("stop") }
    func monitor(turn: TimeWindow?) { turns.append(turn) }
    func monitor(hold: Date?) { holds.append(hold) }
    func registeredHold() -> Date? { heldFile }
    func append(_ line: Transition) { lines.append(line) }
  }

  struct FixedClock: TollClock {
    var now: Date
    var monotonic: MonotonicInstant? {
      MonotonicInstant(bootID: "b", seconds: now.timeIntervalSinceReferenceDate)
    }
    var timeZone: TimeZone { TimeZone(identifier: "Europe/London") ?? .gmt }
  }

  func make() -> (Coordinator<SavedLock>, Fakes, LockStore) {
    let fakes = Fakes()
    let store = LockStore(
      url: FileManager.default.temporaryDirectory.appending(path: "state-\(UUID().uuidString).json")
    )
    return (Coordinator(store: store, shield: fakes, schedule: fakes, log: fakes), fakes, store)
  }

  @Test func refusedCommandsStillReconcile() {
    let (coordinator, fakes, _) = make()
    let outcome = coordinator.run(
      .doorChosen, [.startDoor()], clock: FixedClock(now: date(2026, 11, 17, 15)))
    #expect(outcome.error == .door(.notBlocked))
    #expect(fakes.shields.count == 1)
  }

  @Test func theDoorScheduleStartsAndStops() {
    let (coordinator, fakes, _) = make()
    coordinator.run(
      .edit,
      [
        .finishSetup(sleep: sleepBlock(), home: homePlace),
        .presence(homePlace.id, Presence(isInside: true, at: date(2026, 11, 17, 23))),
      ], clock: FixedClock(now: date(2026, 11, 17, 23)))
    coordinator.run(
      .doorChosen, [.startDoor()], clock: FixedClock(now: date(2026, 11, 17, 23)))
    coordinator.run(
      .doorCancelled, [.cancelDoor], clock: FixedClock(now: date(2026, 11, 17, 23, 0, 30)))
    #expect(fakes.doors == ["start", "stop"])
  }
}
