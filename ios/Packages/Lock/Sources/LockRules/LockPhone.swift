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
  /// Takes away every file of this lock's, the book first. False when one is still there.
  func forget() -> Bool
  /// Puts a book that can't be opened out of the way, as it is, so a new one can begin.
  func setAside() -> Bool
  func runningTimers() -> [String]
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
  func reading(for book: LockBook) -> LockReading
  /// What the clock says by now. A look can be held up long after the time it was given.
  func clock(since began: Date) -> Date
}

extension LockPhone {
  public func clock(since began: Date) -> Date { began }
}

public enum LockRead {
  case book(LockBook, lost: [String])
  /// Written by a newer version of the app: read as well as it can be, and never written over. `mine` is
  /// what this version kept beside it.
  case newer(LockBook, mine: LockBook?)
  /// Nothing of this lock is there yet, and the one before it left its files. The app reads those and
  /// calls `begin`.
  case earlier
  /// Nothing is there. `hadOne` when something says there was. Otherwise the app calls `begin`.
  case none(LockSpare?, hadOne: Bool)
  /// It's there and can't be read now, such as before the phone is first unlocked after a restart.
  case unreadable(LockSpare?)
  /// The place both programs keep their files is missing.
  case nowhere

  /// This lock has never been here.
  package var isFirst: Bool {
    switch self {
    case .earlier, .none(_, hadOne: false): true
    case .book, .newer, .none, .unreadable, .nowhere: false
    }
  }

  func mayHaveOld(_ wake: LockWake) -> Bool {
    switch self {
    case .book, .newer: false
    case .earlier: wake != .app
    case .none, .unreadable, .nowhere: true
    }
  }
}
