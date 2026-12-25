import Foundation
import Promises

/// What iPhone has refused in this wake.
struct Limits: Equatable {
  var mayLock = true
  var mayLockDaytimes = true
  var mayUnlock = true
  /// For a lock that's on already: nothing would wake the lock at its end any more, as when the clock
  /// is set and iPhone refuses the timer for the new time. It never holds past its time, so it opens.
  var mayStay = true
  var mayDaytimesStay = true
}

extension LockBook {
  /// Brings everything up to `now`: ends what's over, starts what's due, and writes it down. Run at
  /// every wake, from scratch, so it doesn't matter which wake came and which was lost.
  mutating func settle(
    at now: Date, in calendar: Calendar, _ wake: LockWake, _ limits: Limits = Limits()
  ) {
    if setUpAt == nil, isSetUp, canLock, pause?.isSettingUp != true {
      setUpAt = now
      letGoOfEverything(at: now, in: calendar)
    }
    let locks = locksOn
    moveUnlock(at: now, in: calendar, limits)
    endWhatIsOver(at: now, wake)
    if !limits.mayStay, let on = night {
      night = nil
      ended = Ended(night: on.night, at: now)
    }
    if !limits.mayDaytimesStay {
      skippedToday += daytimeOn.map { SkippedToday(id: $0.id, until: now) }
      daytimeOn = []
    }
    if !later.isEmpty || !laterApps.isEmpty {
      let before = begunWithout(at: now, in: calendar)
      applyLater(at: now, aLockEnded: locksOn < locks)
      letGo(ofWhatBeganSince: before, at: now, in: calendar)
    }
    record(at: now, in: calendar)
    endPause(at: now)
    startNight(at: now, in: calendar, wake, limits)
    startDaytimes(at: now, in: calendar, limits)
    if !isHolding, unlock?.isOpen != true { unlock = nil }
    hearFirstLook(at: now, wake)
    counted = thisWeek(counted, at: now, in: calendar)
    countedByDay = thisWeek(countedByDay, at: now, in: calendar)
    skippedToday = skippedToday.suffix(LockNumbers.pastKept)
    forgetDeletedApps(at: now, in: calendar)
  }

  // MARK: The 5 minutes

  private mutating func moveUnlock(at now: Date, in calendar: Calendar, _ limits: Limits) {
    guard var unlock, now >= unlock.opens else { return }
    // Put down during the wait, the phone never opened anything, so nothing is counted.
    let isStillLocked = lastUnlock.map { now < $0 } ?? false
    let willLock = !unlock.endsEarlyLock && endAfterUnlock(in: calendar) != nil
    guard now < unlock.locksAgain, unlock.isOpen || isStillLocked || willLock else {
      self.unlock = nil
      return
    }
    if !limits.mayUnlock, unlock.kind != .urgent {
      self.unlock = nil
      return
    }
    unlock.hasNoTimer = !limits.mayUnlock
    self.unlock = unlock
    guard !unlock.isOpen else { return }
    if unlock.endsEarlyLock {
      endEarlyLock()
      return
    }
    unlock.isOpen = true
    if unlock.kind == .fiveMinutes, willLock {
      unlock.isCounted = true
      if night == nil {
        countedByDay.append(unlock.opens)
      } else {
        counted.append(unlock.opens)
      }
    }
    if night != nil {
      note?.unlockedAt.append(unlock.opens)
      if unlock.kind == .urgent { note?.urgent += 1 }
      if unlock.isCounted { note?.unlocks += 1 }
    }
    self.unlock = unlock
  }

  /// Back to how tonight was before the tap.
  mutating func endEarlyLock() {
    if unlock?.isOpen != true { unlock = nil }
    night = nil
    note = nil
    tonight = tonight.flatMap { was in
      was.before.map { Tonight(night: was.night, span: $0.span, why: $0.why, at: $0.at) }
    }
  }

  // MARK: Ending

  private mutating func endWhatIsOver(at now: Date, _ wake: LockWake) {
    if let on = night, isOver(on.span, at: now) {
      night = nil
      ended = Ended(night: on.night, at: min(now, on.span.unlock))
      let how = end(of: on.span, at: now, wake)
      note?.end = how
    }
    for on in daytimeOn where isOver(on.span, at: now) {
      // New times start after this, and never in the middle.
      skippedToday.append(SkippedToday(id: on.id, until: min(now, on.span.unlock)))
    }
    daytimeOn = daytimeOn.filter { !isOver($0.span, at: now) }
  }

  /// Past its end. Or the clock was set back so far that it hasn't begun or would run too long: then
  /// nobody knows how much is left, and apps unlock.
  private func isOver(_ span: Span, at now: Date) -> Bool {
    now >= span.unlock || now < span.lock - LockNumbers.clockMoved
  }

  /// Only after the nights it covered are written down.
  private mutating func endPause(at now: Date) {
    guard let over = pause, let until = over.until, until <= now else { return }
    past.pauses = Past.adding(over, to: past.pauses)
    pause = nil
    pauseEnded = until
    freeUntil = max(freeUntil ?? until, until)
  }

  // MARK: Starting

  private mutating func startNight(
    at now: Date, in calendar: Calendar, _ wake: LockWake, _ limits: Limits
  ) {
    if let on = night {
      let isAway = on.from == nil && isAwayTonight(at: now)
      if on.isAway, !isAway { freeUntil = now }
      night?.isAway = isAway
      return
    }
    guard let due = due(at: now, in: calendar) else { return }
    let chosen = tonight.flatMap { $0.night == due.night ? $0 : nil }
    let byHand = chosen?.why == .byHand
    if note?.night != due.night {
      let usual = byHand ? usualSpan(due.night, in: calendar) : nil
      note = NightNote(night: due.night, planned: usual ?? due.span)
    }
    if !byHand, isAwayTonight(at: now) {
      note?.whyNotDue = .notAtHome
      freeUntil = now
      return
    }
    // Too little is left to be worth it, and iPhone takes no timer that short. It stays too late for this
    // lock, also when its end is moved.
    guard due.span.unlock.timeIntervalSince(now) >= LockNumbers.shortest else {
      ended = Ended(night: due.night, at: now)
      return
    }
    note?.whyNotDue = nil
    guard canLock, limits.mayLock else {
      note?.blocked = true
      return
    }
    let own = usualSpan(due.night, in: calendar)?.lock
    let early = byHand ? own.map { $0.timeIntervalSince(now) } ?? 0 : 0
    night = NightOn(
      night: due.night, span: due.span, since: now, from: byHand ? chosen?.from : nil,
      early: early > 0, undoUntil: byHand ? chosen?.undoUntil : nil)
    let start = early >= 60 ? .early(minutes: Int(early / 60)) : start(of: due, at: now, wake)
    note?.start = start
    note?.lockedAt = now
    note?.from = byHand ? chosen?.from : nil
    if start == .firstUse { note?.firstUse = now }
  }

  private mutating func startDaytimes(at now: Date, in calendar: Calendar, _ limits: Limits) {
    for index in daytimeOn.indices {
      let place = daytime.first { $0.id == daytimeOn[index].id }?.place
      daytimeOn[index].isAway = isAway(from: place, at: now)
    }
    guard limits.mayLockDaytimes else { return }
    for lock in daytime
    where canLock(lock.id) && !isOn(lock.id) && !isAway(from: lock.place, at: now) {
      guard let span = due(lock, at: now, in: calendar) else { continue }
      guard span.unlock.timeIntervalSince(now) >= LockNumbers.shortest else {
        skippedToday.append(SkippedToday(id: lock.id, until: now))
        continue
      }
      daytimeOn.append(DaytimeLockOn(id: lock.id, span: span))
    }
  }
}
