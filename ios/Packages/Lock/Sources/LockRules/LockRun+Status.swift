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

  /// Nothing can be read, so nothing can be written down either. The ways out still open apps.
  func withoutFile(_ spare: LockSpare?, _ command: LockCommand?, at now: Date)
    -> LockResult?
  {
    guard let command else { return nil }
    let isShut = phone.isShut()
    let opens = isShut && command.isWayOut
    if opens { phone.set(.open, []) }
    let status = LockStatus.withoutFile(
      isShut && !opens, until: spare?.until, isKept: !opens, at: now)
    let why = command.isWayOut ? LockAnswer.Refusal.notLocked : .readOnly
    return LockResult(
      book: LockBook(), answer: opens ? .done(status) : .refused(why, status))
  }
}
