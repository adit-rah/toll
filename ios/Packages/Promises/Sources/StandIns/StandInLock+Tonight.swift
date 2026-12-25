import Foundation
import Promises

/// The commands that change one night. The last choice wins, and a lock that has started is never moved.
extension StandInLock {
  func change(
    _ command: LockCommand, _ kept: inout Kept, _ next: (night: Night, span: Span)?, at now: Date
  ) -> LockAnswer.Refusal? {
    guard kept.isSetUp else { return .notSetUp }
    if case .undo(let from) = command { return undo(&kept, next, from: from, at: now) }
    guard next?.span.contains(now) != true else { return .alreadyLocked }
    guard let target = tonight(kept, next, at: now) else { return .notSetUp }
    let night = target.night
    let usual = target.span
    // Measured from the usual time, so asking twice can't go twice as far.
    let own = usualSpan(kept, night)?.lock ?? usual.lock
    let before = kept.nights[night].map { ($0.span, $0.why) }
    switch command {
    case .lockNow:
      guard isNear(own, Span(lock: now, unlock: usual.unlock)) else { return .tooEarly }
      kept.nights[night] = Tonight(
        span: Span(lock: now, unlock: usual.unlock), why: .byHand, before: before,
        undoUntil: now.addingTimeInterval(10))
    case .lockLater(let date):
      guard date > now, date < usual.unlock else { return .tooLate }
      guard date.timeIntervalSince(own) <= LockCommand.latest else { return .tooMuchLater }
      guard isNear(own, Span(lock: date, unlock: usual.unlock)) else { return .tooEarly }
      kept.nights[night] = Tonight(span: Span(lock: date, unlock: usual.unlock), why: .later)
    case .turnIn(let date, let friend):
      guard date > now else { return .tooLate }
      guard date < usual.lock else { return nil }
      guard isNear(own, Span(lock: date, unlock: usual.unlock)) else { return .tooEarly }
      kept.nights[night] = Tonight(
        span: Span(lock: date, unlock: usual.unlock), why: .turnIn(with: friend))
    case .tonight(let span):
      guard span.lock > now else { return .tooLate }
      guard span.minutes >= 15 else { return .tooShort }
      guard span.minutes <= 14 * 60 else { return .tooLong }
      kept.nights[self.night(of: span, kept)] = Tonight(span: span, why: .planned)
    case .skipTonight: kept.nights[night] = Tonight(span: usual, why: .skipped)
    case .useUsualTonight: kept.nights[night] = nil
    default: break
    }
    return nil
  }

  /// The night a planned lock is for: the one whose usual lock it overlaps.
  private func night(of span: Span, _ kept: Kept) -> Night {
    let night = Night(containing: span.lock, in: calendar)
    return [night, night.adding(-1, in: calendar), night.adding(1, in: calendar)].first {
      usualSpan(kept, $0).map { $0.lock < span.unlock && span.lock < $0.unlock } ?? false
    } ?? night
  }

  /// At most 6 hours early, and never a lock of over 14 hours.
  private func isNear(_ usual: Date, _ span: Span) -> Bool {
    usual.timeIntervalSince(span.lock) <= 6 * 3600 && span.minutes <= 14 * 60
  }

  /// The night a change is about: tonight, skipped or not, or else the next one with a lock.
  private func tonight(_ kept: Kept, _ next: (night: Night, span: Span)?, at now: Date) -> (
    night: Night, span: Span
  )? {
    let night = Night(containing: now, in: calendar)
    if kept.nights[night]?.why == .skipped, let span = usualSpan(kept, night), span.unlock > now {
      return (night, span)
    }
    if let span = usualSpan(kept, night), span.unlock > now, !kept.ended.contains(night) {
      return (night, kept.nights[night]?.span ?? span)
    }
    return next
  }

  private func undo(
    _ kept: inout Kept, _ next: (night: Night, span: Span)?, from: Doorway, at now: Date
  ) -> LockAnswer.Refusal? {
    guard let next, let tonight = kept.nights[next.night], let until = tonight.undoUntil else {
      return .nothingToUndo
    }
    guard now < until.addingTimeInterval(from == .widget ? 290 : 0) else { return .tooLate }
    let usual = tonight.before?.why == .skipped ? nil : tonight.before?.span
    if tonight.before == nil, let own = usualSpan(kept, next.night), own.lock <= now {
      return .nothingToUndo
    }
    if let usual, usual.lock <= now { return .nothingToUndo }
    kept.nights[next.night] = tonight.before.map { Tonight(span: $0.span, why: $0.why) }
    return nil
  }
}
