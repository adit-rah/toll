import Foundation
import Promises

/// The commands about one night. The last choice wins, and a lock that has started is never moved.
extension LockBook {
  mutating func change(
    _ command: LockCommand, at now: Date, asked: Date, in calendar: Calendar, _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard isSetUp else { return .notSetUp }
    guard night == nil else { return .alreadyLocked }
    if command == .useUsualTonight {
      if let tonight, isSince(asked, tonight.at) { return .tooLate }
      tonight = nil
      return nil
    }
    // Only a lock by hand joins hours that have begun.
    let isByHand = if case .lockNow = command { true } else { false }
    guard
      let target = (isByHand ? begun(at: now, in: calendar) : nil)
        ?? target(at: now, in: calendar)
    else { return .notSetUp }
    let chosen = tonight.flatMap { $0.night == target.night ? $0 : nil }
    if let chosen, isSince(asked, chosen.at) { return .tooLate }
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
      tellAgain(target.night, in: calendar)
      tonight = Tonight(
        night: target.night, span: span, why: .byHand, from: from, at: asked,
        before: chosen.map { .init(span: $0.span, why: $0.why, at: $0.at) },
        undoUntil: now + LockNumbers.undo)
    case .lockLater(let date):
      guard date > now, unlock.timeIntervalSince(date) >= LockNumbers.shortest else {
        return .tooLate
      }
      guard date.timeIntervalSince(own.lock) <= LockCommand.latest else { return .tooMuchLater }
      return choose(Span(lock: date, unlock: unlock), .later, target.night, own, at: asked)
    case .turnIn(let date, let friend):
      guard date > now else { return .tooLate }
      let isDue = next(after: now, in: calendar)?.night == target.night
      // Theirs is earlier already, so nothing changes. Never later.
      if isDue, date >= target.span.lock { return nil }
      let lock = own.lock > now ? min(date, own.lock) : date
      guard unlock.timeIntervalSince(lock) >= LockNumbers.shortest else { return .tooLate }
      return choose(
        Span(lock: lock, unlock: unlock), .turnIn(with: friend), target.night, own, at: asked)
    case .tonight(let span):
      guard span.lock > now else { return .tooLate }
      guard span.seconds >= LockNumbers.shortest else { return .tooShort }
      let night = night(of: span, in: calendar)
      // One night at a time: a later one can't undo a skip that's still to come.
      if let tonight, tonight.night < night, tonight.span.unlock > now { return .tooEarly }
      return choose(span, .planned, night, usualSpan(night, in: calendar) ?? span, at: asked)
    case .skipTonight:
      tonight = Tonight(night: target.night, span: target.span, why: .skipped, at: asked)
    default: break
    }
    return nil
  }

  private mutating func choose(
    _ span: Span, _ why: Changed, _ night: Night, _ own: Span, at asked: Date
  ) -> LockAnswer.Refusal? {
    if let wrong = isTooFar(span, own) { return wrong }
    tonight = Tonight(night: night, span: span, why: why, at: asked)
    return nil
  }

  private func isTooFar(_ span: Span, _ own: Span) -> LockAnswer.Refusal? {
    if own.lock.timeIntervalSince(span.lock) > LockNumbers.earliest { return .tooEarly }
    return span.seconds > LockNumbers.longest ? .tooLong : nil
  }

  /// The night a planned lock is for: the one whose usual lock it overlaps, or else comes shortly before.
  private func night(of span: Span, in calendar: Calendar) -> Night {
    let night = Night(containing: span.lock, in: calendar)
    let near = [night, night.adding(-1, in: calendar), night.adding(1, in: calendar)]
      .compactMap { night in
        usualSpan(night, in: calendar).map { Due(night: night, span: $0) }
      }
    let overlapped = near.first { $0.span.lock < span.unlock && span.lock < $0.span.unlock }
    let next = near.filter {
      $0.span.lock > span.lock && isInstead(span, of: $0.span, within: LockNumbers.earliest)
    }
    .min { $0.span.lock < $1.span.lock }
    return (overlapped ?? next)?.night ?? night
  }

  /// Hours are chosen for a sleep at most this long before its usual lock. A later one is another sleep:
  /// after a change of shift, or the same evening again after a flight.
  func isInstead(_ chosen: Span, of usual: Span, within limit: TimeInterval) -> Bool {
    usual.lock.timeIntervalSince(chosen.lock) <= limit
  }

  /// Back to how it was before the tap, unless apps would be locked by now anyway. Whoever asked in time
  /// has it, however long the lock took to get to it, and it's about the lock they saw.
  mutating func undo(_ from: Doorway, at now: Date, asked: Date, in calendar: Calendar)
    -> LockAnswer.Refusal?
  {
    guard isSetUp else { return .notSetUp }
    guard wasLocked(at: asked), var until = night?.undoUntil else { return .nothingToUndo }
    // A widget is redrawn late, so its button is still there.
    if from == .widget { until += LockNumbers.undoFromWidget - LockNumbers.undo }
    guard asked < until else { return .tooLate }
    var before = self
    before.endEarlyLock()
    guard before.due(at: now, in: calendar) == nil else { return .nothingToUndo }
    // It joined hours that had been let go, and they're let go again.
    if let begun = before.begun(at: now, in: calendar), before.isOver(begun.span) {
      before.letGo(begun, at: now, because: before.tonight?.isSkipped == true)
    }
    self = before
    return nil
  }
}
