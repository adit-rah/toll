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
  /// Does something while no other program is at the lock.
  let alone: @Sendable (() -> Void) -> Void

  /// For the app, which can ask iPhone about access.
  public init(phone: String?, access: @escaping @Sendable () -> Access) {
    self.init(phone: phone, access: access, lastBook: LastBook(.here), make: Self.onThisPhone)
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
    LockHere().answer(.tap, command, tapped: Tapped(one)).0
  }

  /// For whoever can't wait for it.
  static func lookAside() {
    let done = Awake.hold()
    _ = Aside {
      look(.place)
      done()
    }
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
    let tap = tap(at: now)
    let done = Awake.hold()
    last.asking.withLock { $0 += 1 }
    // It waits for whichever extension is at work, and a page mustn't.
    let (answer, isUnfinished) = await onItsOwn {
      defer { last.asking.withLock { $0 -= 1 } }
      return self.answer(wake, command, places, answersFirst: wake == .app, heard: tap)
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
    guard last.asking.withLock({ $0 }) == 0 else { return }
    let before = says(at: now)
    _ = run(.app, heard: tap(at: now))
    // Nobody waited for the timers iPhone just refused.
    if says(at: now) != before { hasChanged() }
  }

  /// "It's urgent" for when the lock can't be asked: everything is being deleted, or the app couldn't
  /// start it. It waits for no other program. Nothing is set to lock these apps again, so where the
  /// lock can be asked, send it the command instead.
  public static func openAll() {
    WayOutUsed.here.again()
    #if os(iOS)
      LockRun(PhoneLock(AppleScreenTime(), SharedFolder(), in: .current, .init()), in: .current)
        .openAll()
    #endif
  }

  /// This lock has never been here. `begin` is next, with what the one before it left, what came with a
  /// backup, or nothing.
  public var isFirstTime: Bool { lock(asksAccess: false)?.peek().isFirst ?? false }
  public func begin(with start: LockStart, at now: Date = Date()) async {
    let tap = tap(at: now)
    await onItsOwn {
      _ = work(heard: tap, .app) { lock, now, _, _, _ in
        LockRun(lock, in: .current).begin(with: start, id: UUID(), at: now)
      }
    }
  }

  func run(
    _ wake: LockWake, _ command: LockCommand? = nil, _ places: [UUID: Bool] = [:],
    tapped: Tapped? = nil, answersFirst: Bool = false, heard: Tap? = nil
  ) -> (LockAnswer?, isUnfinished: Bool) {
    var known = PhoneLock.Known()
    (known.places, known.tapped) = (places, tapped)
    // An extension is new at every call, and 19 shields a call would be all of its time.
    let isFirst = last.isFirst.withLock { isFirst in
      defer { if command == nil, wake == .app { isFirst = false } }
      return isFirst && lastBook != nil
    }
    let result = work(known, heard: heard ?? tap(at: Date()), wake, command) {
      lock, now, asked, wake, command in
      LockRun(lock, in: .current, opensStrays: isFirst, answersFirst: answersFirst, asked: asked)
        .wake(wake, command, id: UUID(), at: now)
    }
    last.isUnsaved.withLock { $0 = result?.status.state == .broken(.filesUnusable) }
    return (result?.answer, result?.isUnfinished ?? false)
  }

  /// Keeps how this look left the phone, for the pages.
  private func noting(_ look: () -> LockResult?) -> LockResult? {
    let opened = lastBook?.used.times ?? 0
    lastBook?.lookBegins()
    let result = look()
    lastBook?.lookEnds(
      result.map {
        .init(book: $0.saved, isShut: $0.isShut, timers: $0.book.timerNames, opened: opened)
      })
    return result
  }

  /// When someone asked, and what the phone's own seconds were as the lock heard of it.
  struct Tap {
    var at: Date
    /// How long ago that was already.
    var ago: TimeInterval
    var ticks: Ticks?
  }
  func tap(at date: Date) -> Tap {
    let lock = lock(asksAccess: false)
    return Tap(
      at: date, ago: max(0, lock?.made(or: date).timeIntervalSince(date) ?? 0),
      ticks: lock?.known.ticks)
  }

  /// `body` gets the time as its look begins, and so does everything the phone says of itself. Before that
  /// iPhone may have suspended this program, and hours may be gone. Someone who goes by the time from before
  /// locks or opens apps at the wrong one. `asked` is now without that wait, which the phone's own seconds
  /// tell: somebody may have set the clock meanwhile.
  private func work(
    _ known: PhoneLock.Known = .init(), heard tap: Tap, _ wake: LockWake,
    _ command: LockCommand? = nil,
    _ body: (PhoneLock, _ now: Date, _ asked: Date, LockWake, LockCommand?) -> LockResult?
  ) -> LockResult? {
    func waited(_ lock: PhoneLock) -> TimeInterval {
      guard let ticks = lock.known.ticks, let was = tap.ticks else { return tap.ago }
      return tap.ago + ticks.seconds - was.seconds
    }
    // Whether the app may lock changes nothing for whoever wants out, and that answer can take seconds.
    let asksAccess = command?.isWayOut != true
    return last.inLine(isFirst: command?.isWayOut == true) {
      noting {
        LookTurn.take(
          command, wake, alone: alone, { lock(known, asksAccess: asksAccess) },
          now: { $0.made(or: tap.at + waited($0)) }
        ) { lock, now, wake, command in
          let asked = now - waited(lock)
          // To the second it's the tap itself, and the bare way out was given the same.
          return body(
            lock, now, abs(asked.timeIntervalSince(tap.at)) < 1 ? tap.at : asked, wake, command)
        }
      }
    }
  }
  @Sendable static func aloneInTheFolder(_ body: () -> Void) {
    if let folder = SharedFolder() { folder.alone(body) } else { body() }
  }

  func lock(
    _ known: PhoneLock.Known = .init(), asksAccess: Bool = true, isForPage: Bool = false
  ) -> PhoneLock? {
    var known = known
    known.phone = phone
    known.isForPage = isForPage
    if isForPage {
      known.access = lastBook?.access
    } else if asksAccess {
      // It can take a while, so the clock comes after.
      known.access = askAccess()
    }
    known.ticks = PhoneClock.ticks()
    return make(known, lastBook)
  }

  /// Another program answers this too, and never on a page's thread.
  func askAccess() -> Access? {
    let question = lastBook?.asksAccess()
    let answer = access?()
    if let question, let answer { lastBook?.hears(answer, to: question) }
    return answer
  }

  @Sendable private static func onThisPhone(_ known: PhoneLock.Known, _ last: LastBook?)
    -> PhoneLock?
  {
    #if os(iOS)
      let (screenTime, folder) = (AppleScreenTime(), SharedFolder())
      var known = known
      (known.ticks, known.date) = PhoneClock.now()
      return PhoneLock(
        screenTime, folder, in: .current, known, lastBook: last, clock: { Date() })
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
  /// How many are waiting for an answer.
  let asking = Mutex(0)
  /// What an answer didn't wait for, and what's asked behind a page. Each is one at a time, whatever Screen
  /// Time does, and on no thread that anything else needs.
  let rest = DispatchQueue(label: "lock.rest", qos: .userInitiated)
  let behind = DispatchQueue(label: "lock.behind", qos: .userInitiated)
  private let line = DispatchSemaphore(value: 1)
  /// This program's looks one after the other, in the order of the taps. Only so long: the one before may be
  /// waiting for iPhone, and they can go on side by side.
  func inLine<T>(isFirst: Bool, _ look: () -> T) -> T {
    let isMine = line.wait(timeout: .now() + (isFirst ? 0 : LockNumbers.inLine)) == .success
    defer { if isMine { line.signal() } }
    return look()
  }
  /// The app's first look also opens shields that nobody wrote down.
  let isFirst = Mutex(true)
  /// What a page was last told, and for when.
  typealias Shown = (status: LockStatus, at: Date)
  let shown = Mutex<Shown?>(nil)
  /// In a struct, because a closure in a `Mutex` by itself gets one call deeper each time it's read.
  struct Hears { let call: @Sendable () -> Void }
  let hears = Mutex<Hears?>(nil)
}
