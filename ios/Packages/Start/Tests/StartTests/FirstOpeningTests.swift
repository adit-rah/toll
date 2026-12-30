import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// A lock whose every look outlasts what a start waits for.
private final class SlowToLook: StartingLock {
  private let lock: PretendLock
  let looks = Mutex(0)
  init() { lock = PretendLock(PretendStart()) }
  var isFirstTime: Bool { false }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {}
  func look(at now: Date) async {
    looks.withLock { $0 += 1 }
    try? await Task.sleep(for: StartWaits.app.lock + .seconds(1))
  }
  func inMind() -> (any LockInMind)? { nil }
  func whenChanged(_ hears: @escaping @Sendable () -> Void) {}
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock.send(command, at: now)
  }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}

/// The file of what was asked of the lock, which doesn't answer until it's told to.
private final class SilentNote: Storing {
  /// What the last opening left: one command, not done.
  let left = NightRules(unlocksAWeek: 5)
  private let held = DispatchSemaphore(value: 0)
  private let state = Mutex((isAnswered: false, value: LockAsked?.none, isWritten: false))
  var isAnswered: Bool { state.withLock { $0.isAnswered } }

  func answer() {
    state.withLock { $0.isAnswered = true }
    held.signal()
  }
  func read() -> SavedStore<LockAsked>.Reading {
    if !isAnswered { held.wait() }
    held.signal()
    let (isWritten, value) = state.withLock { ($0.isWritten, $0.value) }
    if isWritten {
      if let value { return .value(value) }
      return .nothing
    }
    return .value(LockAsked([.init(.setRules(left), at: now)], openedBy: "2"))
  }
  func write(_ value: LockAsked) -> SavedStore<LockAsked>.Wrote {
    state.withLock { ($0.value, $0.isWritten) = (value, true) }
    return .saved
  }
  func change(_ body: (inout LockAsked?) -> Void) -> SavedStore<LockAsked>.Wrote { .saved }
  func delete() -> Bool {
    state.withLock { ($0.value, $0.isWritten) = (nil, true) }
    return true
  }
  func reshape() -> Went { .done }
  var isUnseen: Bool { false }
  var triesAgain: Bool { false }
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// The first opening after a restart, when iPhone is slow to answer.
@Suite struct FirstOpeningTests {
  /// Something else is still being read, and that mustn't hold back the pages.
  @MainActor @Test func thePagesAreToldAsSoonAsThePlanIsRead() async {
    let (gate, friends) = (Gate(), Gate())
    var slow = Phone()
    (slow.planWaits, slow.friendsWaits) = (gate, friends)
    let host = AppHost(
      Starter(PretendStart(slow)), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    var toldBeforeAll = false
    host.changed = {
      guard host.isKnown, host.started.friends == nil else { return }
      toldBeforeAll = true
      friends.open()
    }
    // Friends come in the end, so that nothing hangs when the pages aren't told.
    let atLast = Task {
      try? await Task.sleep(for: .seconds(30))
      friends.open()
    }
    defer { atLast.cancel() }
    await host.fillIn { gate.open() }
    #expect(toldBeforeAll)
  }

  @Test func aLockThatsAlwaysSlowToLookIsHandedOutOnceItsReady() async {
    let lock = SlowToLook()
    let starter = Starter(PretendStart(real: lock))
    #expect(await starter.start(at: now, in: calendar).reading.contains(.lock))
    let more = await starter.rest(at: now, in: calendar)
    #expect(more?.lock != nil && more?.reading.isEmpty == true)
    // And it's looked at again, behind.
    for _ in 0..<500 where lock.looks.withLock({ $0 }) < 2 {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(lock.looks.withLock { $0 } == 2)
  }

  @Test func theEarlierAppIsClearedAwayWithoutBeingWaitedFor() async {
    let gate = Gate()
    var held = Phone()
    (held.clearWaits, held.oldReminders) = (gate, true)
    let phone = PretendStart(held)
    let app = await Starter(phone).start(at: now, in: calendar)
    #expect(app.lock != nil)
    #expect(phone.phone.oldReminders)
    gate.open()
    for _ in 0..<500 where phone.phone.oldReminders {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(!phone.phone.oldReminders)
  }

  /// A start at launch, and another as the app comes to the front.
  @Test func theEarlierAppIsClearedAwayOnceHoweverOftenTheLockIsReadied() async {
    let phone = PretendStart()
    let starter = Starter(phone)
    _ = await starter.start(at: now, in: calendar)
    _ = await starter.start(at: now, in: calendar)
    for _ in 0..<500 where !phone.asked.contains("clear") {
      try? await Task.sleep(for: .milliseconds(10))
    }
    try? await Task.sleep(for: .milliseconds(200))
    #expect(phone.asked.filter { $0 == "clear" }.count == 1)
    #expect(phone.asked.filter { $0.hasPrefix("look ") }.count == 2)
  }

  @Test func thePageComesThoughTheNoteOfWhatWasAskedNeverAnswers() async throws {
    let note = SilentNote()
    var phone = SimStart(SimPhone(), rest: PretendStart())
    phone.note = note
    let starter = Starter(phone)
    let start = Task { await starter.start(at: now, in: calendar) }
    let app = await soon(start, within: .seconds(20))
    // Whatever becomes of the test, the file answers in the end.
    defer { note.answer() }
    let came = try #require(app, "the start never came back")
    #expect(came.lock != nil && came.plan != nil)
    // What was left is still there to be taken over, and it's asked again at the next start.
    #expect(!note.isAnswered)
    note.answer()
    _ = await starter.start(at: now, in: calendar)
    for _ in 0..<1000 where came.lock?.rules() != note.left {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(came.lock?.rules() == note.left)
  }

  @Test func thePageComesThoughJustTheLockIsNeverWritten() async throws {
    let gate = Gate()
    var held = Phone()
    (held.choice, held.choiceWaits) = (true, gate)
    let phone = PretendStart(held)
    let starter = Starter(phone)
    let start = Task { await starter.start(at: now, in: calendar) }
    let app = await soon(start, within: .seconds(20))
    defer { gate.open() }
    #expect(app?.messages != nil, "the start never came back")
    guard app != nil else { return }
    // A deletion waits for the write, so that nothing is written after everything is gone.
    let deleting = Task { await starter.deleteEverything(at: now, in: calendar) }
    try? await Task.sleep(for: .seconds(1))
    #expect(!phone.asked.contains("delete"))
    gate.open()
    _ = await deleting.value
    let asked = phone.asked
    let written = try #require(asked.firstIndex(of: "choice"))
    let deleted = try #require(asked.firstIndex { $0.hasPrefix("delete") })
    #expect(written < deleted)
  }

  @Test func theDiaryHearsHowLongTheLocksStepsTook() async {
    let phone = PretendStart()
    _ = await Starter(phone).start(at: now, in: calendar)
    let all: Set = ["lock mark", "clearEarlier", "lock look"]
    for _ in 0..<500 where phone.timed.withLock({ $0 }) != all {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(phone.timed.withLock { $0 } == all)
  }
}
