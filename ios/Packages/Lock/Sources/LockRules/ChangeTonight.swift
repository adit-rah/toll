import Foundation
import Promises

/// The commands about one night. The last choice wins, and a lock that has started is never moved.
extension LockBook {
  mutating func change(
    _ command: LockCommand, at now: Date, in calendar: Calendar, _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard isSetUp else { return .notSetUp }
    if case .undo(let from) = command { return undo(from, at: now, in: calendar) }
    guard night == nil else { return .alreadyLocked }
    guard let target = target(at: now, in: calendar) else { return .notSetUp }
    let chosen = tonight.flatMap { $0.night == target.night ? $0 : nil }
    // Measured from the usual time, so asking twice can't go twice as far.
    let own = usualSpan(target.night, in: calendar) ?? target.span
    let unlock = target.span.unlock

    switch command {
    case .lockNow(let from):
      let span = Span(lock: now, unlock: unlock)
      if let wrong = isTooFar(span, own) { return wrong }
      guard unlock.timeIntervalSince(now) >= LockNumbers.shortest else { return .tooLate }
      guard canLock else { return .notSetUp }
      guard limits.mayLock else { return .timerRefused }
      let undo = from == .widget ? LockNumbers.undoFromWidget : LockNumbers.undo
      tonight = Tonight(
        night: target.night, span: span, why: .byHand, from: from, at: now,
        before: chosen.map { .init(span: $0.span, why: $0.why, at: $0.at) }, undoUntil: now + undo)
    case .lockLater(let date):
      guard date > now, unlock.timeIntervalSince(date) >= LockNumbers.shortest else {
        return .tooLate
      }
      guard date.timeIntervalSince(own.lock) <= LockNumbers.latest else { return .tooMuchLater }
      return choose(Span(lock: date, unlock: unlock), .later, target.night, own, at: now)
    case .turnIn(let date, let friend):
      guard date > now else { return .tooLate }
      let isDue = next(after: now, in: calendar)?.night == target.night
      // Theirs is earlier already, so nothing changes. Never later.
      if isDue, date >= target.span.lock { return nil }
      let lock = own.lock > now ? min(date, own.lock) : date
      guard unlock.timeIntervalSince(lock) >= LockNumbers.shortest else { return .tooLate }
      return choose(
        Span(lock: lock, unlock: unlock), .turnIn(with: friend), target.night, own, at: now)
    case .tonight(let span):
      guard span.lock > now else { return .tooLate }
      guard span.seconds >= LockNumbers.shortest else { return .tooShort }
      let night = night(of: span, in: calendar)
      return choose(span, .planned, night, usualSpan(night, in: calendar) ?? span, at: now)
    case .skipTonight:
      tonight = Tonight(night: target.night, span: target.span, why: .skipped, at: now)
    case .useUsualTonight:
      if chosen != nil { tonight = nil }
    default: break
    }
    return nil
  }

  private mutating func choose(
    _ span: Span, _ why: Changed, _ night: Night, _ own: Span, at now: Date
  ) -> LockAnswer.Refusal? {
    if let wrong = isTooFar(span, own) { return wrong }
    tonight = Tonight(night: night, span: span, why: why, at: now)
    return nil
  }

  private func isTooFar(_ span: Span, _ own: Span) -> LockAnswer.Refusal? {
    if own.lock.timeIntervalSince(span.lock) > LockNumbers.earliest { return .tooEarly }
    return span.seconds > LockNumbers.longest ? .tooLong : nil
  }

  /// The night a planned lock is for: the one whose usual lock it overlaps.
  private func night(of span: Span, in calendar: Calendar) -> Night {
    let night = Night(containing: span.lock, in: calendar)
    return [night, night.adding(-1, in: calendar), night.adding(1, in: calendar)].first {
      usualSpan($0, in: calendar).map { $0.lock < span.unlock && span.lock < $0.unlock } ?? false
    } ?? night
  }

  /// Back to how it was before the tap, unless apps would be locked by now anyway.
  private mutating func undo(_ from: Doorway, at now: Date, in calendar: Calendar)
    -> LockAnswer.Refusal?
  {
    guard let on = night, var until = on.undoUntil else { return .nothingToUndo }
    // A widget is redrawn late, so its button is still there.
    if from == .widget { until = max(until, on.since + LockNumbers.undoFromWidget) }
    guard now < until else { return .tooLate }
    var before = self
    before.endEarlyLock()
    guard before.due(at: now, in: calendar) == nil else { return .nothingToUndo }
    self = before
    return nil
  }
}
