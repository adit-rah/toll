import Foundation
import Pages
import Promises
import Words

/// Days when nothing is set to lock tonight, by their choice.
extension Screen {
  mutating func due() {
    lockTime(below: words.notLockedYet)
    lockButtons()
  }

  /// "Lock now" and "Lock later", side by side, each only while the lock would take it.
  mutating func lockButtons() {
    guard now.lock.span != nil, now.mayLockNow else { return }
    var blocks: [PageButton] = []
    let unlock = now.clock(now.lockNowWould?.unlock ?? now.now)
    switch now.answer(.lockNow(from: .app)) {
    // The lock has the night down as on and nothing is shut: iPhone never called it. Having it look
    // is what shuts them.
    case .refused(.alreadyLocked, _) where !now.lock.isLocked:
      blocks = [button("look", shared.lockNow, .outline)]
    case let answer where answer.status.isLocked:
      if case .refused = answer { break }
      blocks = [button("lock-now", words.lockNowSpoken(unlock), .outline)]
    default: break
    }
    if now.canLockLater { blocks.append(button("lock-later", words.lockLater, .outline)) }
    others = blocks
    beside = blocks.count > 1
  }

  /// Why "Lock now" isn't there, where someone would look for it.
  var whyNoLockNow: Phrase? {
    switch now.lock.state {
    case .open where now.mayLockNow, .away where now.mayLockNow, .due: break
    case .skipped where now.after(.useUsualTonight)?.isLocked == false && now.isNearlyUnlock:
      return nearlyUnlock
    default: return nil
    }
    return switch now.answer(.lockNow(from: .app)) {
    case .refused(.alreadyLocked, _) where !now.lock.isLocked: nil
    case .refused(let why, _): words.refusal(why)
    case let answer where answer.status.isLocked: nil
    default: now.isNearlyUnlock ? nearlyUnlock : nil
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
    } else if !now.isNearlyUnlock, let span = after.span, span.lock > now.now,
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
    let locks = now.after(.resume)?.isLocked == true
    main = button("on", locks ? words.turnOnAndLock : words.turnBackOn)
  }

  /// Nothing of the evening happens while the lock is off. The alarm does.
  private mutating func stillComing(startsAgain day: Phrase? = nil) {
    if let alarm = now.ring(after: now.night) {
      list.append(Row("alarm", time: Phrase(now.clock(alarm)), words.alarmStillRings))
    }
    if let day {
      list.append(Row("starts-again", time: day, words.startsAgain, end: .nothing(nil)))
    }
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
    lockButtons()
  }
}
