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
  private let last = LastLook()
  /// Only the app keeps one: it asks again and again, and the monitor has little room.
  private let lastBook: LastBook?
  private let make: @Sendable (PhoneLock.Known, LastBook?) -> PhoneLock?

  /// For the app, which can ask iPhone about access.
  public init(phone: String?, access: @escaping @Sendable () -> Access) {
    self.init(phone: phone, access: access, lastBook: LastBook(), make: Self.onThisPhone)
  }
  private init() { self.init(phone: nil, access: nil, lastBook: nil, make: Self.onThisPhone) }
  init(
    phone: String?, access: (@Sendable () -> Access)?, lastBook: LastBook?,
    make: @escaping @Sendable (PhoneLock.Known, LastBook?) -> PhoneLock?
  ) {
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
    last.asking.withLock { $0 += 1 }
    // It waits for whichever extension is at work, and a page mustn't.
    let (answer, isUnfinished) = await Task.detached {
      defer { last.asking.withLock { $0 -= 1 } }
      return run(wake, command, places, answersFirst: wake == .app, at: now)
    }.value
    guard isUnfinished else {
      done()
      return answer
    }
    let rest = Task.detached {
      finish(at: now + began.duration(to: .now).seconds)
      done()
    }
    last.rest.withLock { $0 = rest }
    return answer
  }
  /// When everything the last answer didn't wait for is done.
  func isDone() async { await last.rest.withLock { $0 }?.value }

  /// Sets the timers an answer didn't wait for. Someone who's asking something now goes first: that look
  /// sets them, or is followed by one of these too.
  private func finish(at now: Date) {
    if last.asking.withLock({ $0 }) == 0 { _ = run(.app, nil, at: now) }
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
    await Task.detached {
      work { lock in
        noting { LockRun(lock, in: .current).begin(with: start, id: UUID(), at: now) }
      }
    }.value
  }

  private func run(
    _ wake: LockWake, _ command: LockCommand? = nil, _ places: [UUID: Bool] = [:],
    tapped: Tapped? = nil, answersFirst: Bool = false, at now: Date = Date()
  ) -> (LockAnswer?, isUnfinished: Bool) {
    var (answer, isUnfinished): (LockAnswer?, Bool) = (nil, false)
    var known = PhoneLock.Known()
    (known.places, known.tapped) = (places, tapped)
    work(known) { lock in
      let isFirst = last.isFirst.withLock { isFirst in
        defer { if command == nil, wake == .app { isFirst = false } }
        return isFirst
      }
      let run = LockRun(
        lock, in: .current, opensStrays: isFirst, answersFirst: answersFirst)
      let result = noting { run.wake(wake, command, id: UUID(), at: now) }
      (answer, isUnfinished) = (result?.answer, result?.isUnfinished ?? false)
      last.isUnsaved.withLock { $0 = result?.status.state == .broken(.filesUnusable) }
    }
    return (answer, isUnfinished)
  }

  /// Keeps how this look left the phone, for the pages.
  @discardableResult
  private func noting(_ look: () -> LockResult?) -> LockResult? {
    let opened = WayOutUsed.times
    lastBook?.lookBegins()
    let result = look()
    lastBook?.lookEnds(
      result.map {
        .init(book: $0.saved, isShut: $0.isShut, timers: $0.book.timerNames, opened: opened)
      })
    return result
  }

  /// Another program changed the lock since this one's last look, so a page was shown what the file
  /// says. This asks the phone, off the page's thread, for the next time.
  func askPhone() async {
    // What a program is doing right now looks wrong halfway, and not a second later.
    for wait in [0.0, 1] {
      try? await Task.sleep(for: .seconds(wait))
      guard let lastBook, let quiet = lastBook.quiet, let lock = lock(asksAccess: false),
        case .book(let book, _) = lock.peek()
      else { return }
      let opened = WayOutUsed.times
      let seen = LastBook.Seen(
        book: book, isShut: lock.isShut(), timers: lock.runningTimers(), opened: opened)
      if wait > 0 || seen.isShut != book.shut.isEmpty {
        return lastBook.saw(seen, since: quiet)
      }
    }
  }

  private func work(_ known: PhoneLock.Known = .init(), _ body: (PhoneLock) -> Void) {
    guard let lock = lock(known) else { return }
    guard let folder = SharedFolder() else { return body(lock) }
    folder.alone { body(lock) }
  }

  private func lock(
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
private final class LastLook: Sendable {
  let isUnsaved = Mutex(false)
  /// How many are waiting for an answer.
  let asking = Mutex(0)
  let rest = Mutex<Task<Void, Never>?>(nil)
  /// The app's first look also opens shields that nobody wrote down.
  let isFirst = Mutex(true)
}

extension LockHere: LockPart {
  public func status(at now: Date) -> LockStatus {
    defer { askIfUnsure() }
    let status =
      lock(isForPage: true).map { LockRun($0, in: .current).status(at: now) }
      ?? LockBook().status(at: now, in: .current)
    return last.isUnsaved.withLock { $0 } && !status.isLocked ? status.unsaved : status
  }
  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await ask(command, at: now) ?? .refused(.readOnly, status(at: now))
  }
  public func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    defer { askIfUnsure() }
    return lock(isForPage: true).map {
      LockRun($0, in: .current).would(command, id: UUID(), at: now)
    } ?? .refused(.readOnly, status(at: now))
  }
  private func askIfUnsure() {
    guard let lastBook, lastBook.mustAsk() else { return }
    Task.detached {
      await askPhone()
      lastBook.asked()
    }
  }
  /// One reading of the file for all five.
  public func notes() -> LockNotes {
    let book = book
    return LockNotes(
      usual: book.usual, rules: book.rules, daytime: book.daytime, nights: book.nights,
      places: book.places)
  }
  public func nights() -> [NightRecord] { book.nights }
  public func usual() -> UsualHours? { book.usual }
  public func rules() -> NightRules { book.rules }
  public func daytime() -> [DaytimeLock] { book.daytime }
  public func places() -> [SavedPlace] { book.places }
}
