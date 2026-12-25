import Foundation
import Testing

@testable import Lock

/// Ways the lock can fail on a real phone, each shown by a test that expects the right thing and
/// is marked as known to fail. Whoever fixes one takes its mark off: the test then fails by itself
/// if the mark is forgotten.
struct KnownFaultsTests {
  /// iPhone as the coordinator sees it, with timers that can be refused.
  final class Phone: ShieldPort, SchedulePort, LogPort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var shields: [ShieldPlan] = []
    var windows: [[TimeWindow]] = []
    var lines: [Transition] = []
    var hold: Date?
    var refusesWindows = false
    var refusesPause = false
    var hours: WeeklySchedule?

    var isLocked: Bool { shields.last.map { !$0.isOff } ?? false }

    func apply(_ plan: ShieldPlan) { shields.append(plan) }
    func monitor(windows: [TimeWindow]) throws {
      if refusesWindows { throw CancellationError() }
      self.windows.append(windows)
    }
    func keep(hours: WeeklySchedule, hold: Date?) { self.hours = hours }
    func registeredHours() -> WeeklySchedule? { hours }
    func startDoor(_ door: Door, config: LockConfig) throws {
      if refusesPause { throw CancellationError() }
    }
    func stopDoor() {}
    func monitor(turn: TimeWindow?) {}
    func monitor(hold: Date?) { self.hold = hold }
    func registeredHold() -> Date? { nil }
    func append(_ line: Transition) { lines.append(line) }
  }

  /// The state file as one wake finds it: closed, or a newer build's.
  final class File: StatePort, @unchecked Sendable {
    // Test-only fake, used from one thread.
    var state: SavedLock
    var access: StateAccess?
    var opened: () -> Void = {}

    init(_ state: SavedLock, access: StateAccess? = .saved) {
      self.state = state
      self.access = access
    }

    func load() -> SavedLock { state }
    func update<T>(
      _ body: (inout SavedLock, StateAccess) -> T, written: (T, StateAccess) -> Void
    ) -> Stored<T>? {
      opened()
      guard let access else { return nil }
      var next = state
      let value = body(&next, access)
      if access == .saved { state = next }
      written(value, access)
      return Stored(value: value, access: access)
    }
  }

  /// The wall clock, and how far it has been moved from real time.
  struct Clock: TollClock {
    var now: Date
    var moved: TimeInterval = 0
    var monotonic: MonotonicInstant? { boot(now, shift: moved) }
    var timeZone: TimeZone { london.timeZone }
  }

  let phone = Phone()

  func wake(
    _ store: any StatePort<SavedLock>, _ cause: ReconcileCause, _ now: Date,
    _ commands: [LockAction] = [], moved: TimeInterval = 0
  ) -> Coordinator<SavedLock>.Outcome {
    Coordinator(store: store, shield: phone, schedule: phone, log: phone)
      .run(cause, commands, clock: Clock(now: now, moved: moved))
  }

  let bed = date(2026, 11, 17, 22, 30)

  // MARK: A pause

  /// iPhone refuses the pause's timer. The apps open all the same, and nothing locks them again.
  @Test func aPauseWithoutATimerDoesntUnlock() {
    let file = File(setUp())
    _ = wake(file, .windowStart, bed)
    phone.refusesPause = true
    _ = wake(file, .doorChosen, date(2026, 11, 17, 23), [.startDoor()])
    _ = wake(file, .foreground, date(2026, 11, 17, 23, 1))
    withKnownIssue("a refused pause timer is ignored") {
      #expect(phone.isLocked)
    }
  }

  /// The wake that opens a pause comes after the pause's own end: it never unlocked anything.
  @Test func aPauseThatNeverOpenedIsntSpent() {
    let file = File(setUp())
    _ = wake(file, .windowStart, bed)
    _ = wake(file, .doorChosen, date(2026, 11, 17, 23), [.startDoor()])
    _ = wake(file, .doorStart, date(2026, 11, 17, 23, 20))
    #expect(phone.shields.allSatisfy { !$0.isOff })
    withKnownIssue("a pause whose wakes came late is spent without unlocking") {
      #expect(file.state.nightSupply.spent == 0)
    }
  }

  /// iPhone corrects its clock by a second during the lock, so the lock's own time is a second
  /// behind when the pause's timer fires: the apps stay open until the next one, minutes later.
  @Test func aPauseEndsAtItsTimer() {
    let file = File(setUp())
    _ = wake(file, .windowStart, bed)
    _ = wake(file, .doorChosen, date(2026, 11, 17, 23), [.startDoor()])
    _ = wake(file, .doorStart, date(2026, 11, 17, 23, 1, 2), moved: 1)
    #expect(!phone.isLocked)
    _ = wake(file, .doorEnd, date(2026, 11, 17, 23, 11), moved: 1)
    withKnownIssue("a timer a moment early for the lock's own clock doesn't lock again") {
      #expect(phone.isLocked)
    }
  }

  // MARK: The files

  #if os(Linux)
    /// Without the shared folder each part of the app would keep a lock of its own, in a folder
    /// iPhone empties. Only here: on a Mac the folder is always given.
    @Test func noSharedFolderIsntATemporaryOne() {
      withKnownIssue("a missing shared folder falls back to a temporary one") {
        let temporary = FileManager.default.temporaryDirectory.path
        #expect(!AppGroup.file("state.json").path.hasPrefix(temporary))
      }
    }
  #endif

  /// The state file is gone while the hours beside it say a night is on.
  @Test func aMissingFileDoesntUnlock() {
    let store = LockStore(
      url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"))
    phone.hours = .everyDay(usual)
    _ = wake(store, .windowStart, bed)
    withKnownIssue("a missing file is read as a lock nobody set up") {
      #expect(!phone.shields.contains(.off))
      #expect(!phone.windows.contains([]), "every timer is stopped")
      #expect(phone.hours == .everyDay(usual), "and the hours kept beside it are wiped")
    }
  }

  /// The apps someone chose can't be read. Nothing is locked, and the lock says it is.
  @Test func appsThatCantBeReadArentCalledLocked() throws {
    let data = try LockJSON.encoder.encode(setUp())
    var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    var blocks = try #require(json["blocks"] as? [[String: Any]])
    blocks[0]["apps"] = 7
    json["blocks"] = blocks
    var state = try LockJSON.decoder.decode(
      SavedLock.self, from: try JSONSerialization.data(withJSONObject: json))
    let effects = run(&state, bed, .windowStart)
    withKnownIssue("a night without its apps is logged as locked") {
      #expect(effects.shield.isOff != effects.log?.blockOn)
    }
  }

  /// A newer build wrote the file. This one follows it, but iPhone has dropped the timers.
  @Test func aNewerBuildsFileKeepsItsTimers() {
    var state = setUp()
    run(&state, date(2026, 11, 17, 15))
    let file = File(state, access: .readOnly)
    _ = wake(file, .launch, date(2026, 11, 17, 16))
    _ = wake(file, .windowStart, bed)
    #expect(phone.isLocked)
    withKnownIssue("with a newer build's file no timer is put back and no night is logged") {
      #expect(!phone.windows.isEmpty)
      #expect(!phone.lines.isEmpty)
    }
  }

  // MARK: The night's start

  /// The night waits for home, and iPhone never says whether the phone is there.
  @Test func anUnansweredHomeDoesntWaitAllNight() {
    var state = setUp(home: nil)
    run(&state, bed, .windowStart)
    run(&state, date(2026, 11, 18, 3))
    withKnownIssue("a place that never answered is taken as away until morning") {
      #expect(state.isBlocking)
    }
  }

  /// The phone restarted in the evening and nobody has unlocked it: the night's start can't open
  /// the file. Nothing is asked to try again, so once it's unlocked nothing locks.
  @Test func aStartThatCouldntReadIsTriedAgain() {
    let file = File(setUp(), access: nil)
    phone.hours = .everyDay(usual)
    _ = wake(file, .windowStart, bed)
    withKnownIssue("a night's start that can't read the file does nothing and says nothing") {
      #expect(!phone.lines.isEmpty || !phone.windows.isEmpty || phone.hold != nil)
    }
  }

  // MARK: What iPhone refuses

  /// iPhone refuses a night's timer. The app that asked isn't told, so it can't tell anyone.
  @Test func aRefusedTimerIsReported() {
    phone.refusesWindows = true
    let outcome = wake(File(setUp()), .edit, date(2026, 11, 17, 15), [.saveBlock(sleepBlock())])
    withKnownIssue("a refused timer is thrown away") {
      #expect(outcome.error != nil)
    }
  }

  /// Screen Time access was taken away, so iPhone locks nothing.
  @Test func withoutPermissionNothingIsCalledLocked() {
    var state = setUp()
    _ = apply(.screenTime(false), &state, date(2026, 11, 17, 20))
    let effects = run(&state, bed, .windowStart)
    withKnownIssue("without permission the night still says it's locked") {
      #expect(effects.log?.blockOn == false)
      #expect(!state.isBlocking)
    }
  }

  /// A wake that dies while it works on the file leaves nothing to say it ever came.
  @Test func aWakeLeavesATraceBeforeItWorks() {
    let file = File(setUp())
    var before = 0
    file.opened = { before = phone.lines.count }
    _ = wake(file, .windowStart, bed)
    withKnownIssue("a wake is logged only once everything else is done") {
      #expect(before == 1)
    }
  }

  // MARK: The clock

  /// Someone sets the clock back five hours during the lock. It still ends by real time, at 2 am on
  /// that clock, but no timer is set for then: iPhone's own waits for 7.
  @Test func aClockSetBackStillWakesAtTheRealEnd() {
    let file = File(setUp())
    _ = wake(file, .windowStart, bed)
    #expect(phone.isLocked)
    let back: TimeInterval = -5 * 3600
    _ = wake(file, .foreground, date(2026, 11, 17, 18), moved: back)
    #expect(phone.isLocked)
    withKnownIssue("a clock set during a lock moves its timers, and nothing wakes at the real end")
    {
      #expect(phone.hold == date(2026, 11, 18, 2))
    }
  }
}
