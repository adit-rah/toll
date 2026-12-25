import Foundation
import Promises

extension LockBook {
  /// What's true at `now`, from what was written down. It never says apps are locked unless a program
  /// locked them, or that they're unlocked for a while when that time is over.
  public func status(at now: Date, in calendar: Calendar) -> LockStatus {
    let due = due(at: now, in: calendar)
    let next = due ?? next(after: now, in: calendar)
    let night = night?.night ?? next?.night
    return LockStatus(
      state(at: now, due, in: calendar), span: spanOn ?? next?.span, apps: appsShown,
      unlocksLeft: unlocksLeft(at: now, in: calendar), version: LockNumbers.version,
      tonight: tonight.flatMap { $0.night == night ? $0.why : nil },
      daytime: daytimeOn.map { on in
        DaytimeOn(
          id: on.id, name: daytime.first { $0.id == on.id }?.name ?? "", until: on.span.unlock)
      }, waiting: waiting(at: now))
  }

  /// How many apps are locked, or will be tonight.
  private var appsShown: Int {
    guard night == nil, !daytimeOn.isEmpty else { return apps.count }
    return daytimeOn.map { (ownApps(of: $0.id) ?? apps).count }.max() ?? 0
  }

  /// Of everything that's on, from the first lock to the last unlock.
  private var spanOn: Span? {
    guard let last = lastUnlock else { return nil }
    let first = ([night?.span.lock] + daytimeOn.map(\.span.lock)).compactMap { $0 }.min()
    return Span(lock: first ?? last, unlock: last)
  }

  private func waiting(at now: Date) -> Waiting? {
    if later.contains(where: { if case .setUsual = $0 { true } else { false } }) {
      return .newTimes
    }
    if let pause, pause.from > now { return .pause(pause.why, until: pause.until) }
    return nil
  }

  private func state(at now: Date, _ due: Due?, in calendar: Calendar) -> LockState {
    if let trouble { return trouble }
    if let last = lastUnlock { return stateOn(until: last, at: now) }
    if let due, due.span.unlock.timeIntervalSince(now) >= LockNumbers.shortest {
      let ignoresPlace = tonight?.night == due.night && tonight?.why == .byHand
      return isAwayTonight(at: now) && !ignoresPlace ? .away : .due
    }
    if let pause, pause.covers(now), !isTonightAfter(pause, at: now) {
      return .paused(pause.why, until: pause.until)
    }
    if let tonight, tonight.isSkipped, now < tonight.span.unlock,
      tonight.night <= Night(containing: now, in: calendar)
    {
      return .skipped
    }
    return .open
  }

  /// What keeps it from locking at all. It comes before everything: a lock that may not be there is
  /// never called one.
  private var trouble: LockState? {
    if !isSetUp || access == .notAsked {
      if access != .allowed { return .notSetUp(.access) }
      return .notSetUp(apps.data == nil ? .apps : .times)
    }
    if access == .off { return .broken(.accessOff) }
    if !apps.isChosen || !appsReadable || appsVoid { return .broken(.appsGone) }
    return !isAnythingOn && !timers.refused.isEmpty ? .broken(.timersRefused) : nil
  }

  private func stateOn(until last: Date, at now: Date) -> LockState {
    if now >= last { return .overdue(since: last) }
    if let unlock {
      if now >= unlock.locksAgain, unlock.isOpen { return .due }
      if unlock.isOpen {
        return .unlocked(unlock.kind, locksAgain: min(unlock.locksAgain, last))
      }
      if now < unlock.locksAgain { return .waiting(opens: unlock.opens) }
    }
    if shield == .open { return .away }
    let undo = night?.undoUntil.flatMap { $0 > now ? $0 : nil }
    let since = ([night?.since] + daytimeOn.map(\.span.lock)).compactMap { $0 }.min()
    return .locked(
      Locked(
        since: since ?? now, early: night?.early ?? false, undoUntil: undo,
        morning: night.map { $0.span.unlock.timeIntervalSince(now) <= LockNumbers.morning }
          ?? false))
  }

  private func isTonightAfter(_ pause: Pause, at now: Date) -> Bool {
    tonight.map { !$0.isSkipped && $0.at >= pause.at && $0.span.unlock > now } ?? false
  }
}
