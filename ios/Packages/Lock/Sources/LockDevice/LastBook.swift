import Foundation
import LockRules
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
    /// A page was shown what the book says, because nobody knew better.
    var isUnsure = false
    var isAsking = false
  }
  private let kept = Mutex<Kept?>(nil)
  private let looks = Mutex(Looks())

  func book(in data: Data) -> (LockBook, lost: [String])? {
    kept.withLock { $0.flatMap { $0.data == data ? ($0.book, $0.lost) : nil } }
  }
  func keep(_ book: LockBook, _ lost: [String], from data: Data) {
    kept.withLock { $0 = Kept(data: data, book: book, lost: lost) }
  }
  /// The file is gone, and so is what was in it.
  func forget() { kept.withLock { $0 = nil } }

  // MARK: What a page may go by

  func isShut(for book: LockBook) -> Bool {
    looks.withLock { looks in
      // The way out opened everything since, whatever was seen or written before it.
      if WayOutUsed.times != looks.seen?.opened ?? 0 {
        looks.isUnsure = true
        return false
      }
      if let seen = looks.seen, seen.book == book { return seen.isShut }
      looks.isUnsure = true
      return !book.shut.isEmpty
    }
  }
  func timers(for book: LockBook) -> [String] {
    looks.withLock { looks in
      if let seen = looks.seen, seen.book == book { return seen.timers }
      looks.isUnsure = true
      return book.timerNames
    }
  }
  /// The last look couldn't read the file either.
  var isShutWithoutBook: Bool? {
    looks.withLock { looks in
      looks.seen.flatMap { $0.book == nil && $0.opened == WayOutUsed.times ? $0.isShut : nil }
    }
  }
  /// Whether to ask the phone now: a page wasn't sure, and nobody is asking already. Whoever gets a yes
  /// says when it's `asked`.
  func mustAsk() -> Bool {
    looks.withLock { looks in
      defer { looks.isUnsure = false }
      guard looks.isUnsure, !looks.isAsking else { return false }
      looks.isAsking = true
      return true
    }
  }
  func asked() { looks.withLock { $0.isAsking = false } }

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

/// How often this program opened every app without asking the lock.
enum WayOutUsed {
  private static let count = Mutex(0)
  static var times: Int { count.withLock { $0 } }
  static func again() { count.withLock { $0 += 1 } }
}
