import Foundation
import Promises

extension LockCommand {
  /// It changes more than tonight.
  var lasts: Bool {
    switch self {
    case .choose, .refresh, .setUsual, .setRules, .saveDaytime, .deleteDaytime, .savePlace,
      .deletePlace, .deleteEverything:
      true
    default: false
    }
  }
  /// The lock's file is lost, and this is reason enough to begin a new one. While apps are still shut
  /// that opens them, because nothing says what they were shut for: then it's only for someone who
  /// wants no more locking.
  func beginsAgain(isShut: Bool) -> Bool {
    switch self {
    case .choose(_, for: nil): !isShut
    case .pause: isShut
    default: false
    }
  }
  /// These open apps whatever happens, also when nothing can be read or written down.
  package var isWayOut: Bool {
    self == .unlock(.urgent) || self == .unlockForHelp || self == .imUp
  }
}

extension LockBook {
  enum Done: Equatable {
    case now
    /// Kept until apps unlock.
    case fromMorning
    case refused(LockAnswer.Refusal)
  }

  /// `self` has been settled at `now`, and is settled again after this.
  mutating func carryOut(
    _ command: LockCommand, id: UUID, at now: Date, asked: Date, in calendar: Calendar,
    _ limits: Limits
  ) -> Done {
    let before = begunWithout(at: now, in: calendar)
    let skipped = tonight.flatMap { $0.isSkipped ? $0.night : nil }
    // Then "Turn it on" is part of setting up.
    let isStart = command == .resume && pause?.isSettingUp == true
    let done = work(command, id: id, at: now, asked: asked, in: calendar, limits)
    if isStart || !command.mayLockAtOnce {
      letGo(ofWhatBeganSince: before, at: now, in: calendar, wasSkipped: skipped)
    }
    return done
  }

  private mutating func work(
    _ command: LockCommand, id: UUID, at now: Date, asked: Date, in calendar: Calendar,
    _ limits: Limits
  ) -> Done {
    if let wrong = isWrong(command) { return .refused(wrong) }
    if waits(command) {
      later.removeAll { $0.replaces(command) }
      later.append(command)
      return .fromMorning
    }
    let refusal: LockAnswer.Refusal?
    switch command {
    case .choose(let apps, let id):
      if id.map({ isOn($0) && canLock($0) }) ?? (isAnythingOn && canLock) {
        laterApps.removeAll { $0.id == id }
        laterApps.append(AppsOf(id: id, apps: apps))
        return .fromMorning
      }
      use(apps, for: id)
      refusal = nil
    case .refresh(let apps, let id):
      use(apps, for: id)
      refusal = nil
    case .endEarlyLock: refusal = askToEndEarlyLock(id, at: now, asked: asked, in: calendar, limits)
    case .undo(let from): refusal = undo(from, at: now, asked: asked, in: calendar)
    case .lockNow, .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight:
      refusal = change(command, at: now, asked: asked, in: calendar, limits)
    case .unlock(let kind): refusal = unlock(kind, id, at: now, asked: asked, in: calendar, limits)
    case .unlockForHelp:
      unlockForHelp(id, until: asked + LockNumbers.help, at: now, in: calendar)
      refusal = nil
    case .keepLocked:
      if let open = unlock, !open.isOpen {
        // It was about an earlier one.
        if isSince(asked, open.opens - LockNumbers.wait) { return .refused(.tooLate) }
        unlock = nil
      }
      refusal = nil
    case .lockAgain: refusal = lockAgain(at: now, asked: asked, in: calendar)
    case .imUp: refusal = getUp(at: whenUp(asked, by: now))
    case .pause(let why, let until):
      let from = lastUnlock ?? now
      if let until, until <= from { return .refused(.tooLate) }
      pause = Pause(
        why: why, from: from, until: until, at: asked,
        isSettingUp: usual == nil || pause?.isSettingUp == true)
      return from > now ? .fromMorning : .now
    case .resume:
      if pause?.covers(now) == true { freeUntil = now }
      pause = nil
      pauseEnded = nil
      refusal = nil
    default:
      apply(command, at: now, in: calendar)
      refusal = nil
    }
    return refusal.map { .refused($0) } ?? .now
  }

  // MARK: Unlocking

  private mutating func unlock(
    _ kind: UnlockKind, _ id: UUID, at now: Date, asked: Date, in calendar: Calendar,
    _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard isHolding else { return .notLocked }
    // From the tap, however long this took: the same one may have come through the bare way out by now.
    let full = asked + LockNumbers.unlocked
    // Someone in need of help gets the whole time again, however little was left.
    if kind == .urgent, let open = unlock, open.isOpen {
      if open.locksAgain < full || open.kind != .urgent {
        unlock = Unlock(
          id: id, kind: kind, opens: now, locksAgain: max(open.locksAgain, full))
      }
      return nil
    }
    // One at a time. Asking again shows the time that's left.
    if let open = unlock, open.isOpen || (kind == .fiveMinutes && !open.endsEarlyLock) {
      return nil
    }
    if kind == .fiveMinutes, unlocksLeft(at: now, in: calendar) == 0 { return .noUnlocksLeft }
    guard limits.mayUnlock || kind == .urgent else { return .timerRefused }
    let opens = kind == .urgent ? asked : asked + LockNumbers.wait
    unlock = Unlock(
      id: id, kind: kind, opens: max(now, opens), locksAgain: opens + LockNumbers.unlocked)
    if kind == .fiveMinutes { unlock?.from = note?.takeAsked(at: now) }
    return nil
  }

  /// Also with nothing locked, when something can lock before the hour is over.
  mutating func unlockForHelp(_ id: UUID, until end: Date, at now: Date, in calendar: Calendar) {
    if let open = unlock, open.isOpen, open.locksAgain >= end { return }
    unlock = Unlock(id: id, kind: .urgent, opens: .distantPast, locksAgain: end, isOpen: true)
    if !isHolding, !mayShut(before: end, from: now, in: calendar) { unlock = nil }
  }

  private mutating func lockAgain(
    at now: Date, asked: Date, in calendar: Calendar
  ) -> LockAnswer.Refusal? {
    // Between two locks, it's the next one that no longer waits.
    guard isAnythingOn || unlock?.isForHelp == true || endAfterUnlock(in: calendar) != nil else {
      return .notLocked
    }
    guard let open = unlock, open.isOpen else { return .alreadyLocked }
    // Someone was let out since. Of a call for help only the end is known, an hour after it.
    let opens = open.isForHelp ? open.locksAgain - LockNumbers.help : open.opens
    if isSince(asked, opens) { return .tooLate }
    if open.isCounted, now.timeIntervalSince(open.opens) <= LockNumbers.givenBack {
      counted.removeAll { $0 == open.opens }
      countedByDay.removeAll { $0 == open.opens }
      // One that began before the night was never counted in it.
      if night != nil, note?.unlockedAt.contains(open.opens) == true {
        note?.count(open, by: -1)
      }
    }
    if open.isForHelp { wayOuts.append(Self.takenBack(open.locksAgain)) }
    unlock = nil
    return nil
  }

  /// As they said, unless apps locked only after that.
  private func whenUp(_ asked: Date, by now: Date) -> Date {
    night.map { $0.since <= asked } ?? false ? asked : now
  }
  mutating func getUp(at now: Date) -> LockAnswer.Refusal? {
    guard let on = night else { return .notLocked }
    guard on.span.unlock.timeIntervalSince(now) <= LockNumbers.morning else { return .tooEarly }
    night = nil
    if unlock?.isOpen != true { unlock = nil }
    ended = Ended(night: on.night, at: now)
    note?.end = .imUp
    return nil
  }

  private mutating func askToEndEarlyLock(
    _ id: UUID, at now: Date, asked: Date, in calendar: Calendar, _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard let on = night, on.early, wasLocked(at: asked) else { return .notLocked }
    guard let until = usualLockAfterEarly(at: now, in: calendar) else { return .tooLate }
    if unlock?.isOpen == true || unlock?.endsEarlyLock == true { return nil }
    guard limits.mayUnlock else { return .timerRefused }
    unlock = Unlock(
      id: id, kind: .fiveMinutes, opens: now + LockNumbers.wait, locksAgain: until,
      endsEarlyLock: true)
    return nil
  }

  /// When apps would lock without the early one. Nil when that's before the wait would be over.
  func usualLockAfterEarly(at now: Date, in calendar: Calendar) -> Date? {
    var without = self
    without.endEarlyLock()
    let opens = now + LockNumbers.wait
    guard without.due(at: opens, in: calendar) == nil else { return nil }
    // New times saved since start when it ends. They can't make a lock early that no longer is.
    without.applyLater(at: now, aLockEnded: true)
    guard without.due(at: opens, in: calendar) == nil else { return nil }
    return without.next(after: opens, in: calendar)?.span.lock
  }
}
