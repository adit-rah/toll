import Foundation
import Promises

/// Everything that can be asked of the lock: what every part may ask, and what only the app's own
/// pages do.
public enum LockAsk: Equatable, Sendable {
  case command(LockCommand)
  /// The apps to lock, from iPhone's own picker. No id is the night's.
  case choose(AppChoice, for: UUID? = nil)
  /// The same apps, refreshed by iPhone.
  case refresh(AppChoice, for: UUID? = nil)
  /// After "Undo" is gone and before the usual lock time: apps unlock after the wait, and nothing is
  /// counted.
  case endEarlyLock

  /// It changes more than tonight.
  var lasts: Bool {
    switch self {
    case .choose, .refresh: true
    case .endEarlyLock: false
    case .command(let command):
      switch command {
      case .setUsual, .setRules, .saveDaytime, .deleteDaytime, .savePlace, .deletePlace,
        .deleteEverything:
        true
      default: false
      }
    }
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
    _ ask: LockAsk, id: UUID, at now: Date, in calendar: Calendar, _ limits: Limits
  ) -> Done {
    let refusal: LockAnswer.Refusal?
    switch ask {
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
    case .endEarlyLock: refusal = askToEndEarlyLock(id, at: now, in: calendar, limits)
    case .command(let command):
      if let wrong = isWrong(command) { return .refused(wrong) }
      if waits(command) {
        later.removeAll { $0.replaces(command) }
        later.append(command)
        return .fromMorning
      }
      switch command {
      case .lockNow, .undo, .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight:
        refusal = change(command, at: now, in: calendar, limits)
      case .unlock(let kind): refusal = unlock(kind, id, at: now, in: calendar, limits)
      case .keepLocked:
        if unlock?.isOpen == false { unlock = nil }
        refusal = nil
      case .lockAgain: refusal = lockAgain(at: now)
      case .imUp: refusal = getUp(at: now)
      case .pause(let why, let until):
        let from = lastUnlock ?? now
        if let until, until <= from { return .refused(.tooLate) }
        pause = Pause(why: why, from: from, until: until, at: now)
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
    }
    return refusal.map { .refused($0) } ?? .now
  }

  // MARK: Unlocking

  private mutating func unlock(
    _ kind: UnlockKind, _ id: UUID, at now: Date, in calendar: Calendar, _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard isHolding else { return .notLocked }
    // One at a time. Asking again shows the time that's left.
    if let open = unlock, open.isOpen || (kind == .fiveMinutes && !open.endsEarlyLock) {
      return nil
    }
    if kind == .fiveMinutes, unlocksLeft(at: now, in: calendar) == 0 { return .noUnlocksLeft }
    guard limits.mayUnlock || kind == .urgent else { return .timerRefused }
    let opens = kind == .urgent ? now : now + LockNumbers.wait
    unlock = Unlock(id: id, kind: kind, opens: opens, locksAgain: opens + LockNumbers.unlocked)
    return nil
  }

  private mutating func lockAgain(at now: Date) -> LockAnswer.Refusal? {
    guard isAnythingOn else { return .notLocked }
    guard let open = unlock, open.isOpen else { return .alreadyLocked }
    if open.isCounted, now.timeIntervalSince(open.opens) <= LockNumbers.givenBack {
      counted.removeAll { $0 == open.opens }
      countedByDay.removeAll { $0 == open.opens }
      if night != nil { note?.unlocks -= 1 }
    }
    unlock = nil
    return nil
  }

  private mutating func getUp(at now: Date) -> LockAnswer.Refusal? {
    guard let on = night else { return .notLocked }
    guard on.span.unlock.timeIntervalSince(now) <= LockNumbers.morning else { return .tooEarly }
    night = nil
    unlock = nil
    ended = Ended(night: on.night, at: now)
    note?.end = .imUp
    return nil
  }

  private mutating func askToEndEarlyLock(
    _ id: UUID, at now: Date, in calendar: Calendar, _ limits: Limits
  ) -> LockAnswer.Refusal? {
    guard let on = night, on.early else { return .notLocked }
    guard let until = usualLockAfterEarly(at: now, in: calendar) else { return .tooLate }
    if unlock?.isOpen == true || unlock?.endsEarlyLock == true { return nil }
    guard limits.mayUnlock else { return .timerRefused }
    unlock = Unlock(
      id: id, kind: .fiveMinutes, opens: now + LockNumbers.wait, locksAgain: until,
      endsEarlyLock: true)
    return nil
  }

  /// When apps would lock without the early one. Nil when that's before the wait would be over.
  private func usualLockAfterEarly(at now: Date, in calendar: Calendar) -> Date? {
    var without = self
    without.endEarlyLock()
    let opens = now + LockNumbers.wait
    guard without.due(at: opens, in: calendar) == nil else { return nil }
    return without.next(after: opens, in: calendar)?.span.lock
  }
}
