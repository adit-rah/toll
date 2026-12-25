import Foundation
import Promises

extension LockRun {
  /// What's true now, from what was written down and from what iPhone holds shut. It changes nothing.
  public func status(at now: Date) -> LockStatus {
    func says(_ book: LockBook) -> LockStatus {
      book.status(at: now, in: calendar, isShut: phone.isShut())
    }
    switch phone.peek() {
    case .book(let book, _): return says(book)
    case .newer(let theirs, let mine): return says(theirs.with(mine))
    case .earlier, .none(_, hadOne: false): return LockBook().status(at: now, in: calendar)
    case .none(let spare, _), .unreadable(let spare):
      return .withoutFile(phone.isShut(), until: spare?.until, at: now)
    case .nowhere: return .withoutFile(phone.isShut(), until: nil, at: now)
    }
  }

  /// This look couldn't be written down. What's shut stays shut when that's what the file already says,
  /// to the same end. What's open stays open: "It's urgent" may have opened it, and the file can't know.
  func unsaved(
    _ book: LockBook, _ written: LockBook, _ command: LockCommand?, at now: Date
  ) -> LockResult {
    let isWritten = book.shut == written.shut && book.lastUnlock == written.lastUnlock
    if command == nil, isWritten, phone.isShut() {
      return LockResult(book: book, status: book.status(at: now, in: calendar))
    }
    phone.set([])
    let status = book.status(at: now, in: calendar).unsaved
    return LockResult(book: book, status: status, answer: command.map { _ in .done(status) })
  }

  /// The lock's file can't be read. What's shut stays shut only while iPhone has a timer that opens it.
  /// The ways out open it as always.
  func withoutFile(
    _ spare: LockSpare?, _ wake: LockWake, _ command: LockCommand?, at now: Date
  ) -> LockResult {
    let wasShut = phone.isShut()
    let isWayOut = command?.isWayOut == true
    let staysShut = wasShut && !isWayOut && opensLater(spare?.until, wake, at: now)
    if wasShut, !staysShut { phone.set([]) }
    let status = LockStatus.withoutFile(staysShut, until: spare?.until, at: now)
    return LockResult(
      book: LockBook(), status: status,
      answer: command.map { _ in
        guard isWayOut else { return .refused(.readOnly, status) }
        return wasShut ? .done(status) : .refused(.notLocked, status)
      })
  }

  private func opensLater(_ end: Date?, _ wake: LockWake, at now: Date) -> Bool {
    if let end {
      return end > now && end <= now + LockNumbers.longest
        && isSet(LockBook().endTimer(end, in: calendar))
    }
    // Nothing says when. These only ever start after an unlock time, and then apps open.
    func isAfterAnEnd(_ name: String) -> Bool { name.hasPrefix("check.") || name.hasPrefix("end.") }
    if case .timer(let name, _) = wake, isAfterAnEnd(name) { return false }
    return phone.runningTimers().contains(where: isAfterAnEnd)
  }
}
