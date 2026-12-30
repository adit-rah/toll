import Foundation
import LockRules
import Promises
import Synchronization

/// What the app last read, and the file it was in. The file is opened every time, since other programs
/// write it too, but the same one isn't worked out twice. And how its own last look left the phone, so a
/// page never waits for Screen Time to say it: that's another program, and slow.
final class LastBook: Sendable {
  private struct Kept {
    let data: Data
    let book: LockBook
    let lost: [String]
  }
  /// How the phone was left with this book in the file. Nil is no file that could be read.
  struct Seen {
    var book: LockBook?
    var isShut: Bool
    var timers: [String]
    /// How many times this program had opened every app without the lock.
    var opened: Int
  }
  private struct Looks {
    var seen: Seen?
    var begun = 0
    var ended = 0
    /// A page was shown something since the phone was last asked.
    var isWanted = false
    var isAsking = false
  }
  let used: WayOutUsed
  private let kept = Mutex<Kept?>(nil)
  private let looks = Mutex(Looks())

  init(_ used: WayOutUsed) { self.used = used }

  func book(in data: Data) -> (LockBook, lost: [String])? {
    kept.withLock { $0.flatMap { $0.data == data ? ($0.book, $0.lost) : nil } }
  }
  func keep(_ book: LockBook, _ lost: [String], from data: Data) {
    kept.withLock { $0 = Kept(data: data, book: book, lost: lost) }
  }
  /// The file is gone, and so is what was in it.
  func forget() { kept.withLock { $0 = nil } }

  // MARK: What a page may go by

  // None of this is sure. The monitor can be stopped between opening apps and writing that down, or find
  // no room to, and then the file is the same as before. So whoever goes by it also has the phone asked.

  func isShut(for book: LockBook) -> Bool {
    looks.withLock { looks in
      // The way out opened everything since, whatever was seen or written before it.
      if used.times != looks.seen?.opened ?? 0 { return false }
      if let seen = looks.seen, seen.book == book { return seen.isShut }
      return !book.shut.isEmpty
    }
  }
  func timers(for book: LockBook) -> [String] {
    looks.withLock { looks in
      looks.seen.flatMap { $0.book == book ? $0.timers : nil } ?? book.timerNames
    }
  }
  /// For when there's no file to read: how the phone was last seen, whatever the file said then. Nil when
  /// it never was, and then nobody may say that apps are open.
  var isShutWithoutBook: Bool? {
    looks.withLock { looks in looks.seen.map { $0.opened == used.times && $0.isShut } }
  }
  var timersWithoutBook: [String]? { looks.withLock { $0.seen?.timers } }

  /// A page went by this. True when nobody is asking the phone already: then the caller does, for as long
  /// as it `isStillWanted`.
  func isWanted() -> Bool {
    looks.withLock { looks in
      looks.isWanted = true
      defer { looks.isAsking = true }
      return !looks.isAsking
    }
  }
  func isStillWanted() -> Bool {
    looks.withLock { looks in
      defer { looks.isWanted = false }
      looks.isAsking = looks.isWanted
      return looks.isWanted
    }
  }

  // MARK: Whether the app may lock

  /// iPhone's last answer, and which question it was to. Asking can take seconds, so a page goes by this. Nil
  /// before the first one: then what the last look wrote in the book counts.
  private struct Said {
    var access: Access?
    var question = 0
    var asked = 0
  }
  private let said = Mutex(Said())
  var access: Access? { said.withLock { $0.access } }
  func asksAccess() -> Int {
    said.withLock {
      $0.asked += 1
      return $0.asked
    }
  }
  /// Answers can come in another order than they were asked in, and the newest question counts.
  func hears(_ access: Access, to question: Int) {
    said.withLock { if question > $0.question { ($0.access, $0.question) = (access, question) } }
  }

  // MARK: What's seen

  func lookBegins() { looks.withLock { $0.begun += 1 } }
  func lookEnds(_ seen: Seen?) {
    looks.withLock {
      $0.ended += 1
      $0.seen = seen
    }
  }
  /// How many looks there were, or nil while one is going on.
  var quiet: Int? { looks.withLock { $0.begun == $0.ended ? $0.begun : nil } }
  /// For what was asked outside a look. Not if one began since: that one knows better.
  func saw(_ seen: Seen, since quiet: Int) {
    looks.withLock { if $0.begun == quiet, $0.ended == quiet { $0.seen = seen } }
  }
}

/// How often this program opened every app without asking the lock. One for each phone, so that made-up ones
/// know nothing of each other.
final class WayOutUsed: Sendable {
  static let here = WayOutUsed()
  private let count = Mutex(0)
  var times: Int { count.withLock { $0 } }
  func again() { count.withLock { $0 += 1 } }
}
