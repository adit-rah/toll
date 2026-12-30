/// What a program finds of the lock when it looks.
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

  /// The book as it was read, when it was.
  package var known: LockBook? {
    switch self {
    case .book(let book, _): book
    case .newer(let theirs, let mine): theirs.with(mine)
    case .earlier, .none, .unreadable, .nowhere: nil
    }
  }

  /// How many shields may be shut, counted from the first: one for each lock that's on. All of them when
  /// the book can't say. A look that was cut off right after it was written can have left one more.
  package var shields: Int {
    if case .book(let book, let lost) = self, lost.isEmpty { return book.shields }
    return LockNumbers.shields
  }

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

extension LockBook {
  /// Always the first, which every night uses: it costs one call, and whatever goes wrong it's looked at.
  var shields: Int { min(max(locksOn, 1), LockNumbers.shields) }
}
