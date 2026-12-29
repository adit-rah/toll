import Foundation
// Whoever loads the lock on an iPhone gets its commands and its book with it.
@_exported import LockRules
import Promises
import Synchronization

/// The lock on this iPhone, for the app and its extensions. Every one of them does the same thing:
/// looks at the clock, and leaves the phone as it should be.
public struct LockHere: Sendable {
  /// This iPhone's own mark, when the app knows it.
  private let phone: String?
  private let access: (@Sendable () -> Access)?
  let last = LastLook()
  /// Only the app keeps one: it asks again and again, and the monitor has little room.
  let lastBook: LastBook?
  private let make: @Sendable (PhoneLock.Known, LastBook?) -> PhoneLock?
  /// Does something while no other program is at the lock, or once that has taken too long.
  private let alone: @Sendable (() -> Void) -> Void

  /// For the app, which can ask iPhone about access.
  public init(phone: String?, access: @escaping @Sendable () -> Access) {
    self.init(phone: phone, access: access, lastBook: LastBook(), make: Self.onThisPhone)
  }
  private init() { self.init(phone: nil, access: nil, lastBook: nil, make: Self.onThisPhone) }
  init(
    phone: String?, access: (@Sendable () -> Access)?, lastBook: LastBook?,
    alone: @escaping @Sendable (() -> Void) -> Void = Self.aloneInTheFolder,
    make: @escaping @Sendable (PhoneLock.Known, LastBook?) -> PhoneLock?
  ) {
    self.alone = alone
    self.phone = phone
    self.access = access
    self.lastBook = lastBook
    self.make = make
  }

  /// All that an extension does.
  public static func look(_ wake: LockWake) { _ = LockHere().run(wake) }
  /// A button on a locked app. `one` is iPhone's own word for that app or site, when the button asks for
  /// more time in it. `command` is what the button does by itself.
  @discardableResult
  public static func tap(_ one: (any Encodable)?, _ command: LockCommand? = nil) -> LockAnswer? {
    LockHere().run(.tap, command, tapped: Tapped(one)).0
  }

  /// At every opening of the app, and whenever it comes back to the front.
  public func look(at now: Date = Date()) async { await ask(nil, .app, at: now) }
  /// iPhone says they came to a place or left it.
  public func seen(_ places: [UUID: Bool], at now: Date = Date()) async {
    await ask(nil, .place, places, at: now)
  }

  /// Nil when nothing was asked.
  @discardableResult
  public func ask(
    _ command: LockCommand?, _ wake: LockWake = .app, _ places: [UUID: Bool] = [:],
    at now: Date = Date()
  ) async -> LockAnswer? {
    let began = ContinuousClock.now
    let done = Awake.hold()
    last.asking.withLock { $0.append(began) }
    // It waits for whichever extension is at work, and a page mustn't.
    let (answer, isUnfinished) = await onItsOwn {
      defer { last.asking.withLock { $0.removeAll { $0 == began } } }
      return run(wake, command, places, answersFirst: wake == .app, at: now)
    }
    guard isUnfinished else {
      done()
      return answer
    }
    last.rest.async {
      finish(at: now + began.duration(to: .now).seconds)
      done()
    }
    return answer
  }
  /// When everything the last answer didn't wait for is done.
  func isDone() async {
    await withCheckedContinuation { waiting in last.rest.async { waiting.resume() } }
  }

  /// Does what may wait for another program on a thread of its own. Screen Time may never answer, and the
  /// few threads that all of the app's tasks share would run out: then nothing could be tapped at all.
  private func onItsOwn<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
    await withCheckedContinuation { waiting in
      let thread = Thread { waiting.resume(returning: work()) }
      thread.qualityOfService = .userInitiated
      thread.start()
    }
  }

  /// Sets the timers an answer didn't wait for. Someone who's asking something now goes first: that look
  /// sets them, or is followed by one of these too.
  private func finish(at now: Date) {
    // One that's stuck sets none.
    let isAsking = last.asking.withLock {
      $0.contains { $0.duration(to: .now).seconds < LockNumbers.turn }
    }
    guard !isAsking else { return }
    let before = says(at: now)
    _ = run(.app, nil, at: now)
    // Nobody waited for the timers iPhone just refused.
    if says(at: now) != before { hasChanged() }
  }

  /// "It's urgent" for when the lock can't be asked: everything is being deleted, or the app couldn't
  /// start it. It waits for no other program. Nothing is set to lock these apps again, so where the
  /// lock can be asked, send it the command instead.
  public static func openAll() {
    WayOutUsed.again()
    #if os(iOS)
      LockRun(PhoneLock(AppleScreenTime(), SharedFolder(), in: .current, .init()), in: .current)
        .openAll()
    #endif
  }

  /// This lock has never been here. `begin` is next, with what the one before it left, what came with a
  /// backup, or nothing.
  public var isFirstTime: Bool { lock(asksAccess: false)?.peek().isFirst ?? false }
  public func begin(with start: LockStart, at now: Date = Date()) async {
    await onItsOwn {
      var known = PhoneLock.Known()
      known.isLast = true
      work(known) { lock in
        noting(lock) { LockRun(lock, in: .current).begin(with: start, id: UUID(), at: now) }
      }
    }
  }

  private func run(
    _ wake: LockWake, _ command: LockCommand? = nil, _ places: [UUID: Bool] = [:],
    tapped: Tapped? = nil, answersFirst: Bool = false, at now: Date = Date()
  ) -> (LockAnswer?, isUnfinished: Bool) {
    let began = ContinuousClock.now
    var (answer, isUnfinished): (LockAnswer?, Bool) = (nil, false)
    var passed: PhoneLock?
    var known = PhoneLock.Known()
    (known.places, known.tapped) = (places, tapped)
    known.isLast = command == .deleteEverything
    work(known) { lock in
      // An extension is new at every call, and 19 shields a call would be all of its time.
      let isFirst = last.isFirst.withLock { isFirst in
        defer { if command == nil, wake == .app { isFirst = false } }
        return isFirst && lastBook != nil
      }
      let run = LockRun(
        lock, in: .current, opensStrays: isFirst, answersFirst: answersFirst)
      let result = noting(lock) { run.wake(wake, command, id: UUID(), at: now) }
      (answer, isUnfinished) = (result?.answer, result?.isUnfinished ?? false)
      if lock.turn.wasPassed {
        passed = lock
        return
      }
      last.isUnsaved.withLock { $0 = result?.status.state == .broken(.filesUnusable) }
    }
    guard let passed else { return (answer, isUnfinished) }
    let late = afresh(at: now + began.duration(to: .now).seconds)
    guard let command else { return (nil, false) }
    // Written down before anyone went past, so it was done.
    if passed.turn.hasWritten { return (answer, false) }
    guard let late else { return (nil, false) }
    return (command.isWayOut && !late.isLocked ? .done(late) : .refused(.readOnly, late), false)
  }

  /// After a look that others went past. What it was asked isn't done now: that may be hours later. What
  /// Screen Time did as it woke is put right.
  private func afresh(at now: Date) -> LockStatus? {
    var status: LockStatus?
    work { lock in
      let run = LockRun(lock, in: .current)
      status = noting(lock) { run.wake(.tap, id: UUID(), at: lock.clock(since: now)) }?.status
    }
    return status
  }

  /// Keeps how this look left the phone, for the pages.
  @discardableResult
  private func noting(_ lock: PhoneLock, _ look: () -> LockResult?) -> LockResult? {
    let opened = WayOutUsed.times
    lastBook?.lookBegins()
    let result = look()
    lastBook?.lookEnds(
      lock.turn.wasPassed
        ? nil
        : result.map {
          .init(book: $0.saved, isShut: $0.isShut, timers: $0.book.timerNames, opened: opened)
        })
    return result
  }

  private func work(_ known: PhoneLock.Known = .init(), _ body: (PhoneLock) -> Void) {
    guard let lock = lock(known) else { return }
    alone { body(lock) }
  }
  @Sendable private static func aloneInTheFolder(_ body: () -> Void) {
    if let folder = SharedFolder() { folder.alone(body) } else { body() }
  }

  func lock(
    _ known: PhoneLock.Known = .init(), asksAccess: Bool = true, isForPage: Bool = false
  ) -> PhoneLock? {
    var known = known
    known.phone = phone
    known.ticks = PhoneClock.ticks()
    known.isForPage = isForPage
    if asksAccess { known.access = access?() }
    return make(known, lastBook)
  }

  @Sendable private static func onThisPhone(_ known: PhoneLock.Known, _ last: LastBook?)
    -> PhoneLock?
  {
    #if os(iOS)
      return PhoneLock(
        AppleScreenTime(), SharedFolder(), in: .current, known, lastBook: last, clock: { Date() })
    #else
      return nil
    #endif
  }

  /// As it was last written down, for a page to show.
  public var book: LockBook {
    switch lock(asksAccess: false)?.peek() {
    case .book(let book, _): book
    case .newer(let theirs, let mine): theirs.with(mine)
    case .some(.none(_, hadOne: true)): .afterLoss
    default: LockBook()
    }
  }

  /// For what a locked app shows. It only reads. iPhone asks it because the app is shut, so the phone
  /// isn't asked again.
  public static func status(at now: Date) -> LockStatus {
    LockHere().book.status(at: now, in: .current)
  }

  /// Whether iPhone says when it was restarted. Without it, only some changes of the clock are seen.
  public static var knowsRestarts: Bool { PhoneClock.boot != nil }
}

/// The file can't say that it couldn't be written, so the program that tried remembers.
final class LastLook: Sendable {
  let isUnsaved = Mutex(false)
  /// Since when each of those who are waiting for an answer is.
  let asking = Mutex<[ContinuousClock.Instant]>([])
  /// What an answer didn't wait for, and what's asked behind a page. Each is one at a time, whatever Screen
  /// Time does, and on no thread that anything else needs.
  let rest = DispatchQueue(label: "lock.rest", qos: .userInitiated)
  let behind = DispatchQueue(label: "lock.behind", qos: .userInitiated)
  /// The app's first look also opens shields that nobody wrote down.
  let isFirst = Mutex(true)
  /// What a page was last told, and for when.
  let shown = Mutex<(status: LockStatus, at: Date)?>(nil)
  let hears = Mutex<(@Sendable () -> Void)?>(nil)
}
