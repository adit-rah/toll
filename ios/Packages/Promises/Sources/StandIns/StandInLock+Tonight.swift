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
    if command == .useUsualTonight {
      let changed = kept.nights.filter { $0.value.span.unlock > now }.max { $0.key < $1.key }
      if let changed {
        kept.nights[changed.key] = nil
        kept.lifted[changed.key] = now
      }
      return nil
    }
    // Only a lock by hand joins hours that have begun.
    let isByHand = if case .lockNow = command { true } else { false }
    let begun = isByHand ? begun(kept, at: now) : nil
    guard let target = begun ?? upcoming(kept, at: now) else { return .notSetUp }
    let night = target.night
    let usual = target.span
    // Measured from the usual time, so asking twice can't go twice as far.
    let own = usualSpan(kept, night)?.lock ?? usual.lock
    let before = kept.nights[night].map { ($0.span, $0.why, $0.at) }
    switch command {
    case .lockNow:
      let span = Span(lock: now, unlock: usual.unlock)
      if let wrong = isTooFar(span, from: own) { return wrong }
      guard span.minutes >= 15 else { return .tooLate }
      let wasLetGo = usualSpan(kept, night).map { $0.lock <= kept.ended } ?? false
      kept.nights[night] = Tonight(
        span: span, why: .byHand, before: before, undoUntil: now.addingTimeInterval(10), at: now,
        wasLetGo: wasLetGo)
    case .lockLater(let date):
      guard date > now, usual.unlock.timeIntervalSince(date) >= 900 else { return .tooLate }
      guard date.timeIntervalSince(own) <= LockCommand.latest else { return .tooMuchLater }
      if let wrong = isTooFar(Span(lock: date, unlock: usual.unlock), from: own) { return wrong }
      kept.nights[night] = Tonight(
        span: Span(lock: date, unlock: usual.unlock), why: .later, at: now)
    case .turnIn(let date, let friend):
      guard date > now else { return .tooLate }
      // Theirs is earlier already, so nothing changes. Never later.
      if next?.night == night, date >= usual.lock { return nil }
      let lock = own > now ? min(date, own) : date
      let span = Span(lock: lock, unlock: usual.unlock)
      guard span.minutes >= 15 else { return .tooLate }
      if let wrong = isTooFar(span, from: own) { return wrong }
      kept.nights[night] = Tonight(span: span, why: .turnIn(with: friend), at: now)
    case .tonight(let span):
      guard span.lock > now else { return .tooLate }
      guard span.minutes >= 15 else { return .tooShort }
      guard span.minutes <= 14 * 60 else { return .tooLong }
      let night = self.night(of: span, kept)
      let isNearer = kept.nights.contains { $0.key < night && $0.value.span.unlock > now }
      guard !isNearer else { return .tooEarly }
      if let wrong = isTooFar(span, from: usualSpan(kept, night)?.lock ?? span.lock) {
        return wrong
      }
      kept.nights[night] = Tonight(span: span, why: .planned, at: now)
    case .skipTonight: kept.nights[night] = Tonight(span: usual, why: .skipped, at: now)
    default: break
    }
    // Only the last choice is kept.
    if let last = kept.nights.filter({ $0.value.at == now }).keys.min() {
      kept.nights = kept.nights.filter { $0.key == last || $0.value.span.unlock <= now }
    }
    return nil
  }

  /// By hand, and before its usual time. In hours that have begun there's nothing early to end.
  func isEarly(_ kept: Kept, _ on: (night: Night, span: Span)) -> Bool {
    kept.nights[on.night]?.why == .byHand
      && usualSpan(kept, on.night).map { on.span.lock < $0.lock } == true
  }

  /// When apps lock again if this early lock is ended now. Nil when that's before the minute's wait is
  /// over, or never.
  func locksAgain(_ kept: Kept, _ on: (night: Night, span: Span), at now: Date) -> Date? {
    var without = kept
    without.nights[on.night] = kept.nights[on.night]?.before.map {
      Tonight(span: $0.span, why: $0.why, at: $0.at)
    }
    guard lock(without, at: now + 60)?.span.contains(now + 60) != true else { return nil }
    // New times saved since start when it ends. They can't make a lock early that no longer is.
    startWhatWaited(&without)
    guard let next = lock(without, at: now + 60), next.span.lock > now + 60 else { return nil }
    return next.span.lock
  }

  func endEarly(
    _ kept: inout Kept, _ next: (night: Night, span: Span)?, at now: Date
  ) -> LockAnswer.Refusal? {
    guard let next, next.span.contains(now), isEarly(kept, next) else { return .notLocked }
    guard locksAgain(kept, next, at: now) != nil else { return .tooLate }
    if let open = kept.unlocks.last, open.opens <= now, now < open.closes { return nil }
    guard !kept.refusesTimers else { return .timerRefused }
    kept.ending = (next.night, now.addingTimeInterval(60))
    return nil
  }

  /// Setting up, new times and a skip never lock on the spot. A lock whose hours have begun is let go, and the
  /// first one is its next start.
  func letGo(_ kept: inout Kept, at now: Date) {
    if let on = lock(kept, at: now), on.span.lock < now, on.span.contains(now) { kept.ended = now }
  }

  /// A choice whose hours are over. It was instead of the night's usual lock, so that one doesn't come
  /// after it, also when the usual times have moved a little since.
  func forget(_ night: Night, _ kept: inout Kept, at now: Date) {
    guard let one = kept.nights.removeValue(forKey: night) else { return }
    guard let usual = usualSpan(kept, night), usual.unlock > now,
      usual.lock > min(now, one.span.unlock),
      usual.lock.timeIntervalSince(one.span.lock) <= 8 * 3600
    else { return }
    kept.nights[night] = Tonight(
      span: usual, why: .skipped, at: min(now, one.span.unlock),
      hoursOver: one.why == .skipped ? one.hoursOver : one.span
    )
  }

  /// The night a planned lock is for: the one whose usual lock it overlaps, or else comes at most 6 hours
  /// before.
  private func night(of span: Span, _ kept: Kept) -> Night {
    let night = Night(containing: span.lock, in: calendar)
    let near = [night, night.adding(-1, in: calendar), night.adding(1, in: calendar)]
      .compactMap { night in usualSpan(kept, night).map { (night: night, usual: $0) } }
    let overlapped = near.first { $0.usual.lock < span.unlock && span.lock < $0.usual.unlock }
    let next = near.filter {
      let early = $0.usual.lock.timeIntervalSince(span.lock)
      return early > 0 && early <= 6 * 3600
    }.min { $0.usual.lock < $1.usual.lock }
    return (overlapped ?? next)?.night ?? night
  }

  /// At most 6 hours early, and never a lock of over 14 hours.
  private func isTooFar(_ span: Span, from usual: Date) -> LockAnswer.Refusal? {
    if usual.timeIntervalSince(span.lock) > 6 * 3600 { return .tooEarly }
    return span.minutes > 14 * 60 ? .tooLong : nil
  }

  /// The lock a change is about: the next that hasn't begun, skipped or paused or not. Never simply this
  /// evening's: a lock at 10:30 am has begun by noon.
  private func upcoming(_ kept: Kept, at now: Date) -> (night: Night, span: Span)? {
    planned(kept, -1...8, at: now)
      .filter { $0.span.lock > now && $0.span.lock > kept.ended }
      .min { $0.span.lock < $1.span.lock }
  }

  /// The one whose hours hold this moment, also when it was let go, skipped or paused.
  private func begun(_ kept: Kept, at now: Date) -> (night: Night, span: Span)? {
    planned(kept, -1...1, at: now).filter { $0.span.contains(now) }
      .min { $0.span.lock < $1.span.lock }
  }

  private func planned(_ kept: Kept, _ days: ClosedRange<Int>, at now: Date) -> [(
    night: Night, span: Span
  )] {
    let tonight = Night(containing: now, in: calendar)
    return days.compactMap { day in
      let night = tonight.adding(day, in: calendar)
      return (kept.nights[night]?.span ?? usualSpan(kept, night)).map { (night, $0) }
    }
  }

  private func undo(
    _ kept: inout Kept, _ next: (night: Night, span: Span)?, from: Doorway, at now: Date
  ) -> LockAnswer.Refusal? {
    guard let next, let tonight = kept.nights[next.night], let until = tonight.undoUntil else {
      return .nothingToUndo
    }
    guard now < until.addingTimeInterval(from == .widget ? 290 : 0) else { return .tooLate }
    if tonight.wasLetGo {
      kept.nights[next.night] = tonight.before.map {
        Tonight(span: $0.span, why: $0.why, at: $0.at)
      }
      kept.ended = now
      return nil
    }
    let usual = tonight.before?.why == .skipped ? nil : tonight.before?.span
    if tonight.before == nil, let own = usualSpan(kept, next.night), own.lock <= now {
      return .nothingToUndo
    }
    if let usual, usual.lock <= now { return .nothingToUndo }
    defer {
      startWhatWaited(&kept)
      letGo(&kept, at: now)
    }
    kept.nights[next.night] = tonight.before.map { Tonight(span: $0.span, why: $0.why, at: $0.at) }
    return nil
  }
}
