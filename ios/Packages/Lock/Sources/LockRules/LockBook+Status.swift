import Foundation
import Promises

extension LockBook {
  /// What's true at `now`, from what was written down. It never says apps are locked unless a program
  /// locked them, or that they're unlocked for a while when that time is over.
  public func status(at now: Date, in calendar: Calendar) -> LockStatus {
    // On a full disk the file still has a lock that's over while another goes on.
    guard let last = lastUnlock, last > now, locksOver(at: now) else {
      return whatIsTrue(at: now, in: calendar)
    }
    var book = self
    if let on = night, on.span.unlock <= now { book.night = nil }
    book.daytimeOn.removeAll { $0.span.unlock <= now }
    return book.whatIsTrue(at: now, in: calendar)
  }

  private func locksOver(at now: Date) -> Bool {
    night.map { $0.span.unlock <= now } == true || daytimeOn.contains { $0.span.unlock <= now }
  }

  private func whatIsTrue(at now: Date, in calendar: Calendar) -> LockStatus {
    // With too little left to be worth it, it isn't coming any more.
    let due = due(at: now, in: calendar).flatMap { $0.span.isWorthIt(at: now) ? $0 : nil }
    let next = due ?? next(after: now, in: calendar)
    let night = night?.night ?? next?.night
    let state = state(at: now, due, in: calendar)
    return LockStatus(
      state, span: spanOn ?? next?.span, apps: appsShown,
      unlocksLeft: unlocksLeft(at: now, in: calendar), version: LockNumbers.version,
      tonight: tonight.flatMap { $0.night == night ? $0.why : nil },
      daytime: daytimeOn.filter { !$0.isAway && canLock($0.id) }.map { on in
        DaytimeOn(
          id: on.id, name: daytime.first { $0.id == on.id }?.name ?? "", until: on.span.unlock)
      }, waiting: waiting(at: now),
      hasNoTimerToLock: unlock?.isOpen == true && unlock?.hasNoTimer == true,
      daytimeApps: appsOfDaytimes, skippedToday: askedToSkip(at: now),
      daytimeWaiting: daytimesWaiting,
      hoursOver: state == .skipped ? hoursOver(at: now, in: calendar) : nil,
      isNightsOwn: self.night?.isAway == false && canLock)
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
    if access == .allowed, !isHolding, let unlock, unlock.isOpen, now < unlock.locksAgain,
      endAfterUnlock(in: calendar) != nil
    {
      // One lock is over, and the next waits for the 5 minutes.
      return .unlocked(unlock.kind, locksAgain: unlock.locksAgain)
    }
    if access == .allowed, isHolding || isAwayFromAll, let last = lastUnlock {
      return stateOn(until: last, at: now, in: calendar)
    }
    if let trouble { return trouble }
    // A daytime lock whose own apps iPhone no longer knows.
    if isAnythingOn { return .broken(.appsGone) }
    if let due {
      let ignoresPlace = tonight?.night == due.night && tonight?.why == .byHand
      return isAwayTonight(at: now) && !ignoresPlace ? .away : .due
    }
    if let pause, pause.covers(now), !isTonightAfter(pause, at: now) {
      return .paused(pause.why, until: pause.until)
    }
    if isSkipped(at: now, in: calendar) { return .skipped }
    return .open
  }

  private func isSkipped(at now: Date, in calendar: Calendar) -> Bool {
    if hoursOver(at: now, in: calendar) != nil { return true }
    guard let tonight, tonight.isSkipped, tonight.span.lock.timeIntervalSince(now) <= 86_400 else {
      return false
    }
    return now < (usualAfter(tonight, in: calendar) ?? tonight.span).unlock
  }

  /// Hours chosen for tonight that are over, or have too little left to lock for, before the usual lock.
  /// That's so from then on, whether or not anything has looked at the lock.
  private func hoursOver(at now: Date, in calendar: Calendar) -> Span? {
    guard let tonight, night?.night != tonight.night else { return nil }
    if tonight.isSkipped { return now < tonight.span.unlock ? tonight.hoursOver : nil }
    guard isOver(tonight.span) || !tonight.span.isWorthIt(at: now),
      let usual = usualAfter(tonight, in: calendar), now < usual.unlock
    else { return nil }
    return tonight.span
  }

  /// What keeps it from locking at all. It comes before everything: a lock that may not be there is
  /// never called one.
  private var trouble: LockState? {
    if access == .allowed, appsVoid { return .broken(.appsGone) }
    if !isSetUp || access == .notAsked {
      if access != .allowed { return .notSetUp(.access) }
      return .notSetUp(apps.data == nil ? .apps : .times)
    }
    if access == .off { return .broken(.accessOff) }
    if !apps.isChosen || !appsReadable { return .broken(.appsGone) }
    // A daytime lock's own timer keeps no night away. `next` leaves that lock out.
    let isRefused = timers.refused.contains { !$0.hasPrefix("day.") && !$0.hasPrefix("daycheck.") }
    return !isAnythingOn && isRefused ? .broken(.timersRefused) : nil
  }

  private var isAwayFromAll: Bool {
    night?.isAway != false && daytimeOn.allSatisfy(\.isAway)
  }

  private func stateOn(until last: Date, at now: Date, in calendar: Calendar) -> LockState {
    if now >= last { return .overdue(since: last) }
    if let unlock {
      // With no timer they're still open: nothing has looked since.
      if now >= unlock.locksAgain, unlock.isOpen, !unlock.hasNoTimer { return .due }
      if unlock.isOpen {
        let willLock = endAfterUnlock(in: calendar) != nil
        return .unlocked(
          unlock.kind, locksAgain: willLock ? unlock.locksAgain : min(unlock.locksAgain, last))
      }
      if now < unlock.locksAgain { return .waiting(opens: unlock.opens) }
    }
    if !isHolding { return .away }
    let undo = night?.undoUntil.flatMap { $0 > now ? $0 : nil }
    let since = ([night?.since] + daytimeOn.map(\.span.lock)).compactMap { $0 }.min()
    return .locked(
      Locked(
        since: since ?? now, early: night?.early ?? false, undoUntil: undo,
        morning: night.map { $0.span.unlock.timeIntervalSince(now) <= LockNumbers.morning }
          ?? false,
        // While a daytime lock is on too, ending the early one opens nothing.
        locksAgain: night?.early == true && daytimeOn.isEmpty
          ? usualLockAfterEarly(at: now, in: calendar) : nil))
  }

  private func isTonightAfter(_ pause: Pause, at now: Date) -> Bool {
    // One that was missed is over, though its hours aren't.
    tonight.map {
      !$0.isSkipped && $0.at >= pause.at && $0.span.unlock > now && !isOver($0.span)
    } ?? false
  }
}

extension LockBook {
  /// The same, put right by whether iPhone holds apps shut now. Where the two differ, the phone is right.
  func status(at now: Date, in calendar: Calendar, isShut: Bool) -> LockStatus {
    let written = status(at: now, in: calendar)
    // Without access iPhone holds nothing, whatever it answers.
    guard access == .allowed else { return written }
    if case .overdue = written.state { return isShut ? written : written.saying(.open) }
    if written.isLocked == isShut { return written }
    // Apps are opened when a look can't be written down.
    return isShut ? written.saying(.overdue(since: now)) : written.unsaved
  }
}

extension LockStatus {
  /// Without its files the lock doesn't know what it would do.
  var canTellNext: Bool { state != .broken(.filesUnusable) }

  fileprivate func saying(_ state: LockState, hasNoTimerToLock: Bool = false) -> LockStatus {
    let own: Bool? =
      switch state {
      case .open: false
      case .broken(.filesUnusable): nil
      default: isNightsOwn
      }
    return LockStatus(
      state, span: span, apps: apps, unlocksLeft: unlocksLeft, version: version, tonight: tonight,
      daytime: daytime, waiting: waiting, hasNoTimerToLock: hasNoTimerToLock,
      daytimeApps: daytimeApps, skippedToday: skippedToday, daytimeWaiting: daytimeWaiting,
      isNightsOwn: own)
  }

  /// The last look couldn't be written down, so apps are open, and nothing says when they lock again.
  package var unsaved: LockStatus {
    switch state {
    case .broken, .notSetUp: saying(state, hasNoTimerToLock: true)
    default: saying(.broken(.filesUnusable), hasNoTimerToLock: true)
    }
  }

  /// With no file to go by, only the phone says whether apps are locked.
  static func withoutFile(
    _ isShut: Bool, until end: Date?, _ access: Access, at now: Date
  ) -> LockStatus {
    let isShut = isShut && access != .off
    var state = LockState.broken(access == .off ? .accessOff : .filesUnusable)
    if isShut { state = .locked(Locked(since: now)) }
    if isShut, let end, end <= now { state = .overdue(since: end) }
    return LockStatus(
      state, span: isShut ? end.map { Span(lock: min(now, $0), unlock: $0) } : nil, apps: 0,
      unlocksLeft: nil, version: LockNumbers.version, hasNoTimerToLock: !isShut)
  }
}
