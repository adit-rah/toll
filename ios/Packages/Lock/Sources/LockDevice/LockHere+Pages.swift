import Foundation
import LockRules
import Promises
import Synchronization

/// What a page gets. It's drawn on the main thread, so none of this waits for Screen Time: it says what
/// this program last saw, and the phone is asked right behind it.
extension LockHere: LockPart {
  public func status(at now: Date) -> LockStatus {
    let status = says(at: now)
    last.shown.withLock { $0 = (status, now) }
    askBehind()
    return status
  }
  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await ask(command, at: now) ?? .refused(.readOnly, status(at: now))
  }
  public func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    defer { askBehind() }
    return lock(isForPage: true).map {
      LockRun($0, in: .current).would(command, id: UUID(), at: now)
    } ?? .refused(.readOnly, status(at: now))
  }
  /// One reading of the file for all five.
  public func notes() -> LockNotes {
    let book = book
    return LockNotes(
      usual: book.usual, rules: book.rules, daytime: book.daytime, nights: book.nights,
      places: book.places)
  }
  /// Whether apps are shut by what was last written down. Nil when nobody can say: it can't be read, a part of it
  /// is lost, or only the earlier lock left something. False is sure. It waits for no other look, and asks
  /// iPhone only where there's no file at all, which is so before the lock is first set up.
  public var savedShut: Bool? {
    switch lock(asksAccess: false)?.peek() {
    case .book(let book, let lost): book.shut.isEmpty ? (lost.isEmpty ? false : nil) : true
    // What a newer version says beside that, this one can't read.
    case .newer(let theirs, let mine): theirs.with(mine).shut.isEmpty ? nil : true
    case .some(.none(_, hadOne: false)): false
    case .some(.none), .earlier, .unreadable, .nowhere, nil: nil
    }
  }
  public func nights() -> [NightRecord] { book.nights }
  public func usual() -> UsualHours? { book.usual }
  public func rules() -> NightRules { book.rules }
  public func daytime() -> [DaytimeLock] { book.daytime }
  public func places() -> [SavedPlace] { book.places }
}

// MARK: What nobody waited for

extension LockHere {
  /// `hears` is called when the lock would now say something else than it last said, and nobody asked it
  /// to: iPhone refused a timer after the answer, or the phone isn't as this program last saw it. Off the
  /// main thread. There's one listener, and the last one is it.
  public func whenChanged(_ hears: @escaping @Sendable () -> Void) {
    last.hears.withLock { $0 = .init(call: hears) }
  }
  func hasChanged() { last.hears.withLock { $0 }?.call() }

  func says(at now: Date) -> LockStatus {
    let status =
      lock(isForPage: true).map { LockRun($0, in: .current).status(at: now) }
      ?? LockBook().status(at: now, in: .current)
    return last.isUnsaved.withLock { $0 } && !status.isLocked ? status.unsaved : status
  }

  /// One picture of the app reads the status 13 times, and asks once or twice.
  private func askBehind() {
    guard let lastBook, lastBook.isWanted() else { return }
    last.behind.async {
      while lastBook.isStillWanted() {
        let (said, looks) = (last.shown.withLock { $0 }, lastBook.quiet)
        // First, because apps that opened since access was taken away look like a file that couldn't be written.
        _ = askAccess()
        askPhone()
        // A look that's going on tells whoever asked for it.
        if let now = lastBook.quiet, isNews(since: now == looks ? said : nil) { hasChanged() }
        Thread.sleep(forTimeInterval: 0.2)
      }
    }
  }
  /// `said` is what was last read before iPhone was asked. Nobody knows who has read it since: it may not have been
  /// the page, which then still shows the old one.
  private func isNews(since said: LastLook.Shown?) -> Bool {
    if let said, says(at: said.at) != said.status { return true }
    guard let shown = last.shown.withLock({ $0 }) else { return false }
    let status = says(at: shown.at)
    guard status != shown.status else { return false }
    return last.shown.withLock {
      // A page has been told something since, and then it's asked about once more.
      guard $0?.at == shown.at, $0?.status == shown.status else { return false }
      $0 = (status, shown.at)
      return true
    }
  }

  /// Asks the phone how it is, for the next page. It holds nothing meanwhile, the lock's file least of all:
  /// nobody ever waits for it.
  func askPhone() {
    // What a program is doing right now looks wrong halfway, and not a second later.
    for wait in [0, 0.8] {
      Thread.sleep(forTimeInterval: wait)
      guard let lastBook, let quiet = lastBook.quiet, let lock = lock(asksAccess: false) else {
        return
      }
      let opened = lastBook.used.times
      let read = lock.peek()
      let isShut = lock.isShut(among: read.shields, for: read.known ?? LockBook())
      let seen = LastBook.Seen(
        book: read.known, isShut: isShut, timers: lock.runningTimers(), opened: opened)
      let known = read.known.map { lastBook.isShut(for: $0) } ?? lastBook.isShutWithoutBook
      let isExpected = isShut == known || isShut == read.known.map { !$0.shut.isEmpty }
      if wait > 0 || isExpected { return lastBook.saw(seen, since: quiet) }
    }
  }
}
