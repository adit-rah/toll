import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

/// The file with what was asked of the lock, when something is in its way.
@MainActor @Suite(.serialized) struct LockNoteBreakerTests {
  private static let five = LockCommand.setRules(NightRules(unlocksAWeek: 5))
  private static let four = LockCommand.setRules(NightRules(unlocksAWeek: 4))
  private static let times = LockCommand.setUsual(
    UsualHours(every: .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(6, 15))))
  private static let evening = Date(timeIntervalSince1970: 1_772_586_000)

  private func one(_ command: LockCommand, _ second: Double = 0) -> LockAsked.One {
    .init(command, at: Self.evening + second)
  }
  private func start(_ iPhone: SimPhone) -> SimStart {
    SimStart(iPhone, rest: PretendStart(Phone()))
  }

  /// What couldn't be read is still there with what's new, the older first.
  @Test func whatCouldNotBeReadIsJoinedToWhatsNew() async {
    let iPhone = SimPhone()
    let start = start(iPhone)
    start.asked?.write(LockAsked([one(Self.five), one(Self.times, 1)]))
    iPhone.set { $0.isFolderSealed = true }
    let note = LockNote(start, Door())
    #expect(note.left() == [])
    note.write([one(Self.four, 2)])
    await note.written()
    iPhone.set { $0.isFolderSealed = false }
    #expect(start.asked?.read().value?.all == [one(Self.five), one(Self.times, 1)])
    note.write([one(Self.four, 2), one(.skipTonight, 3)])
    await note.written()
    #expect(
      start.asked?.read().value?.all == [
        one(Self.five), one(Self.times, 1), one(Self.four, 2), one(.skipTonight, 3),
      ])
    // What's new is done, and what's left isn't.
    note.write([])
    await note.written()
    #expect(start.asked?.read().value?.all == [one(Self.five), one(Self.times, 1)])
    note.write([], takesOver: true)
    await note.written()
    #expect(start.asked?.read().value == nil)
  }

  /// A newer version wrote it. This one can't read it, and leaves it alone.
  @Test func aNewerVersionsFileStays() async throws {
    let someone = await Someone.ready("tonight")
    let file = someone.iPhone.folder.appendingPathComponent("asked.json")
    let text = #"{"schema":9,"value":{"more":[1]}}"#
    try text.write(to: file, atomically: true, encoding: .utf8)
    guard case .newer = someone.start.asked?.read() else {
      Issue.record("it isn't read as a newer version's")
      return
    }
    let next = await someone.reopened()
    _ = await next.host.carryOut(.send(.lock(Self.five)))
    await next.host.settled()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
    let after = next.iPhone.folder.appendingPathComponent("asked.json")
    #expect((try? String(contentsOf: after, encoding: .utf8)) == text)
  }

  /// The disk was full at the tap, and has room again when they come back. The lock is still stuck, and
  /// iPhone closes the app.
  @Test(arguments: [false, true]) func aTapOnAFullDiskIsWrittenOnceTheresRoom(_ wasLeft: Bool) async
  {
    let someone = await Someone.ready("tonight")
    if wasLeft { someone.start.asked?.write(LockAsked([one(Self.times)])) }
    let next = wasLeft ? Someone(on: someone.iPhone.asItIs()) : someone
    next.now = someone.now
    if wasLeft { await next.launch() }
    next.iPhone.startCounting()
    next.iPhone.stick(.lockWait)
    next.iPhone.set { $0.isFull = true }
    _ = await next.host.carryOut(.send(.lock(Self.five)))
    try? await Task.sleep(for: .milliseconds(200))
    next.iPhone.set { $0.isFull = false }
    let host: AppHost = next.host
    let front = Task { await host.refresh() }
    // On the disk itself: the app's own reading also knows what still waits to be written. Not after so
    // long: a machine with much to do takes its time.
    let file = next.iPhone.folder.appendingPathComponent("asked.json")
    await Someone.until {
      (try? String(contentsOf: file, encoding: .utf8))?.contains("unlocksAWeek") ?? false
    }
    let last = await next.reopened()
    next.iPhone.stick()
    await front.value
    #expect(last.host.snapshot().rules.unlocksAWeek == 5)
  }

  /// Three taps behind a stuck lock: 1, then 5, then new times that iPhone won't have. The lock is asked
  /// again for what those would have stood for, and the 5 stays the last word on its own.
  @Test func aRetryPutsNothingOldOverWhatsNewer() async {
    let someone = await Someone.ready("tonight")
    let lock = RefusingLock(SimLock(someone.iPhone)) {
      if case .setUsual = $0 { .tooManyLockTimes } else { nil }
    }
    let hears = LockHears()
    let now = someone.now
    hears.tellTime { now }
    let ahead = LockAhead(
      lock: lock, phone: someone.start, door: Door(), hears: hears, threads: LockThreads())
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    #expect(ahead.take(.setRules(NightRules(unlocksAWeek: 2)), at: now) != nil)
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    #expect(ahead.take(.setRules(NightRules(unlocksAWeek: 1)), at: now) != nil)
    #expect(ahead.take(Self.five, at: now) != nil)
    #expect(ahead.take(Self.times, at: now) != nil)
    #expect(ahead.rules().unlocksAWeek == 5)
    someone.iPhone.stick()
    await ahead.settled()
    #expect(lock.rules().unlocksAWeek == 5, "\(lock.sent)")
  }
}

/// The made-up iPhone's lock, with iPhone saying no to some of it.
final class RefusingLock: StartingLock {
  private let lock: SimLock
  private let no: Mutex<@Sendable (LockCommand) -> LockAnswer.Refusal?>
  private let all = Mutex<[LockCommand]>([])
  var sent: [LockCommand] { all.withLock { $0 } }
  init(_ lock: SimLock, _ no: @escaping @Sendable (LockCommand) -> LockAnswer.Refusal?) {
    self.lock = lock
    self.no = Mutex(no)
  }
  func refuses(_ new: @escaping @Sendable (LockCommand) -> LockAnswer.Refusal?) {
    no.withLock { $0 = new }
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    all.withLock { $0.append(command) }
    if let why = no.withLock({ $0 })(command) {
      await lock.look(at: now)
      return .refused(why, lock.status(at: now))
    }
    return await lock.send(command, at: now)
  }
  var isFirstTime: Bool { lock.isFirstTime }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    await lock.begin(with: start, nights: nights, at: now)
  }
  func whenChanged(_ hears: @escaping @Sendable () -> Void) { lock.whenChanged(hears) }
  func inMind() -> (any LockInMind)? { lock.inMind() }
  func look(at now: Date) async { await lock.look(at: now) }
  func seen(_ places: [UUID: Bool], at now: Date) async { await lock.seen(places, at: now) }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
  func notes() -> LockNotes { lock.notes() }
}

/// The lock is stuck and the disk is full, so what they tap is nowhere but in the app's memory.
@MainActor @Suite(.serialized) struct NotSavedYetTests {
  private let line = "Your last change isn’t saved yet. We’ll keep trying."

  @Test(arguments: ["tonight", "settings"]) func thePageSaysSoUntilItIs(_ page: String) async {
    let someone = await Someone.ready("tonight", hour: 14).reopened()
    someone.open(PageID(page))
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    someone.iPhone.set { $0.isFull = true }
    var redrawn = 0
    someone.host.changed = { redrawn += 1 }
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.page?.shown.contains(line) == true }
    #expect(someone.page?.shown.contains(line) == true)
    await Someone.until { redrawn > 0 }
    #expect(redrawn > 0, "Nothing told the page")

    // There's room again, and they're back.
    someone.iPhone.set { $0.isFull = false }
    let host: AppHost = someone.host
    Task { await host.refresh() }
    await Someone.until { someone.page?.shown.contains(line) == false }
    #expect(someone.page?.shown.contains(line) == false)
    let next = Someone(on: someone.iPhone.asItIs())
    next.iPhone.stick()
    next.now = someone.now
    await next.launch()
    await next.host.settled()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
    someone.iPhone.stick()
  }

  /// The lock does it before there's room.
  @Test func nothingIsSaidOnceItIsDone() async {
    let someone = await Someone.ready("tonight", hour: 14).reopened()
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    someone.iPhone.set { $0.isFull = true }
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.page?.shown.contains(line) == true }
    someone.iPhone.set { $0.isFull = false }
    someone.iPhone.stick()
    await someone.host.settled()
    #expect(someone.page?.shown.contains(line) == false)
    #expect(someone.host.snapshot().rules.unlocksAWeek == 5)
  }

  /// The lock said yes, and had no room to write that down either.
  @Test func aLockThatCouldntKeepItSaysSo() async {
    let someone = await Someone.ready("tonight", hour: 14).reopened()
    someone.iPhone.set { $0.isFull = true }
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await someone.host.settled()
    #expect(someone.host.snapshot().refusalSaid == .notDone)
    someone.iPhone.set { $0.isFull = false }
    await someone.front()
    #expect(someone.host.snapshot().rules.unlocksAWeek != 5)
    #expect(someone.host.snapshot().refusalSaid == .notDone)
  }
}
