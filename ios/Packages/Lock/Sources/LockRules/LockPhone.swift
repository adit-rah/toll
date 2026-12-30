import Foundation
import Promises

/// The phone, as the lock needs it. Everything here happens while one file is held, so two programs
/// never decide at once.
public protocol LockPhone {
  /// Leaves a mark that this wake began. True when the last one never ended.
  func began(_ wake: LockWake, at now: Date) -> Bool
  func ended()
  /// What couldn't be read is put aside first.
  func read() -> LockRead
  /// The same, touching nothing.
  func peek() -> LockRead
  /// False when it couldn't be saved. `beside` is for a file of this version's own, next to the one a
  /// newer version wrote.
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool
  /// Only the few things beside the book, which can't be read now.
  func write(_ spare: LockSpare)
  /// The way out that was written there.
  func wayOutBeside() -> String?
  /// The one that opened apps without the lock, as its timer is called, and that this look has written it down.
  func bareWayOut() -> String?
  func tookBareWayOut()
  /// Takes away every file of this lock's. False when one is still there.
  func forget() -> Bool
  /// Puts a book that can't be opened out of the way, as it is, so a new one can begin. Where it is
  /// now, or nil when it's still there.
  func setAside() -> String?
  /// No new one could be written, so it goes back: it may open again later.
  func putBack(_ aside: String)
  /// Which of the files put aside are there, from 1 to `LockNumbers.asides`.
  func asides() -> Set<Int>
  func removeAside(_ number: Int)
  /// Takes away what the widget reads. The lock goes on when that fails.
  func removeAnswer()
  func leave(_ answer: WidgetAnswer)
  func runningTimers() -> [String]
  /// The same for whoever changes nothing, with the book as it was read.
  func runningTimers(for book: LockBook) -> [String]
  /// False when iPhone refused it. One with a name that's running takes its place.
  func start(_ timer: LockTimer) -> Bool
  func stop(_ names: [String])
  /// Lifts what the lock before this one holds shut (`OldNames.shields`), and nothing else. True when it
  /// held any.
  @discardableResult
  func liftOld() -> Bool
  /// Whether the lock before this one still holds any shut.
  func isOldShut() -> Bool
  /// Shuts these apps and opens every other. One choice for each lock that's on: iPhone keeps an app
  /// shut while any of them has it.
  func set(_ apps: [AppChoice])
  /// Whether iPhone still holds apps shut for this lock.
  func isShut() -> Bool
  /// The same as `set` and `isShut`, but only for the first few shields (`LockRead.shields`). Each one is
  /// a call to another program. `book` is what was read, for a page: it goes by the last look.
  func set(_ apps: [AppChoice], among count: Int)
  func isShut(among count: Int, for book: LockBook) -> Bool
  /// Opens the shields from this one on, in case one was left.
  func openStrays(from count: Int)
  func reading(for book: LockBook) -> LockReading
  /// When the newest of the other looks began that weren't over as this one began.
  func othersSince() -> Date?
  /// What the clock says by now. A look can be held up long after the time it was given.
  func clock(since began: Date) -> Date
}

extension LockPhone {
  public func clock(since began: Date) -> Date { began }
  public func othersSince() -> Date? { nil }
  public func set(_ apps: [AppChoice], among count: Int) { set(apps) }
  public func isShut(among count: Int, for book: LockBook) -> Bool { isShut() }
  public func runningTimers(for book: LockBook) -> [String] { runningTimers() }
  /// `set` always opens them.
  public func openStrays(from count: Int) {}
  /// One that's only in memory can always read its book.
  public func write(_ spare: LockSpare) {}
  public func wayOutBeside() -> String? { nil }
  public func bareWayOut() -> String? { nil }
  public func tookBareWayOut() {}
}
