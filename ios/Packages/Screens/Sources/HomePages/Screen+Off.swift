import Foundation
import Pages
import Promises
import Words

/// Days when nothing is set to lock tonight, by their choice.
extension Screen {
  mutating func due() {
    lockTime(below: words.notLockedYet)
    if now.lock.span != nil { offerLockNow(shared.lockAppsNow) }
  }

  /// The button when the lock would lock at once, and why not where someone would look for it.
  mutating func offerLockNow(_ label: Phrase) {
    switch now.answer(.lockNow(from: .app)) {
    // The lock has the night down as on and nothing is shut: iPhone never called it. Having it look
    // is what shuts them.
    case .refused(.alreadyLocked, _) where !now.lock.isLocked: main = button("look", label)
    case .refused(let why, _): parts.append(.note(words.refusal(why)))
    case let answer where answer.status.isLocked: main = button("lock-now", label)
    default:
      if now.isNearlyUnlock { parts.append(.note(nearlyUnlock)) }
    }
  }

  private var nearlyUnlock: Phrase {
    words.nearlyUnlock(next: now.lock.next.map { now.atWhen($0.starts) })
  }

  mutating func skipped() {
    // Hours chosen for tonight that are already over weren't skipped.
    let open = now.lock.hoursOver == nil ? words.unlockedTonight : words.appsAreUnlocked
    if let next = now.lock.next {
      headline(
        words.nextLock(now.day(next.starts)), Phrase(now.clock(next.starts)),
        open, opens: true)
    } else {
      headline(words.locking, words.notTonight, open)
    }
    stillComing()
    // Its headline is the longest on home: at the largest text it would carry the button off.
    pinsMain = true
    guard let after = now.after(.useUsualTonight) else { return }
    if after.isLocked {
      main = button("after-all", shared.lockAppsNow)
    } else if now.isNearlyUnlock {
      parts.append(.note(nearlyUnlock))
    } else if let span = after.span, span.lock > now.now,
      span.lock < (now.lock.span?.lock ?? .distantFuture)
    {
      // It has to bring a lock nearer, or there's nothing to take back.
      main = button("after-all", words.lockAfterAll(now.clock(span.lock)))
    }
  }

  mutating func paused(_ until: Date?) {
    if let until {
      // A weekday only names a day within the week.
      let near = until.timeIntervalSince(now.now) < 6 * 86_400
      let day =
        near
        ? Format.weekday(until, in: now.calendar) : Format.monthDay(until, in: now.calendar)
      headline(words.pausedUntil, Phrase(day), words.wontLockTonight)
      stillComing(startsAgain: Phrase(day))
    } else {
      headline(words.locking, words.paused, words.untilTurnedOn)
      stillComing()
    }
    question()
    let locks = now.after(.resume)?.isLocked == true
    main = button("on", locks ? words.turnOnAndLock : words.turnBackOn)
  }

  /// Nothing of the evening happens while the lock is off. The alarm does.
  private mutating func stillComing(startsAgain day: Phrase? = nil) {
    var rows: [Row] = []
    if let alarm = now.ring(after: now.night) {
      rows.append(Row("alarm", time: Phrase(now.clock(alarm)), words.alarmStillRings))
    }
    if let day {
      rows.append(Row("starts-again", time: day, words.startsAgain, end: .nothing(nil)))
    }
    guard !rows.isEmpty else { return }
    parts.append(.heading(shared.comingUp))
    parts.append(.rows(rows))
  }

  /// Setup holds the lock until "Start", which is all there is to do about it.
  mutating func held() {
    headline(shared.setupIsntFinished, words.nothingLocks)
    comingUp()
    main = button("setup", shared.continueSetup)
  }

  mutating func away() {
    // Not "Not tonight": coming home locks.
    headline(words.onlyHome, words.notNow)
    comingUp()
    if now.mayLockNow { offerLockNow(shared.lockAppsNow) }
  }
}
