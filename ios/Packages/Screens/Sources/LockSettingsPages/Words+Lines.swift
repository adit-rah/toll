import Foundation
import Words

/// Every sentence, in every form it takes, so a test can read them all.
extension LockSettingsWords {
  public var lines: [Line] {
    let at = "12:05\u{a0}am"
    let headlines = [lockedApps, nightLock, whenToLock, weekendTimes, howMany, onlyAtHome]
    let buttons = [addAnother, weekendDiffers, turnOnHere, setHomeHere, turnItOff, openSettings]
    let texts = [
      onlyChecks, awayStaysOpen, onlyHomeKept, beAtHome, appsLockAtHome, lockEverywhere,
      needsAlways, locationIsOff, homeNotSet, changeAfter, couldNotTell,
      callsAlwaysWork, notLockedYet, appsAreUnlocked, paused, later("1\u{a0}hour").phrase,
      otherWeekend(at).phrase,
      locks(1, from: at, to: at), locks(6, from: at, to: at), lockedUntil(at), startTomorrow,
      appsAfterUnlock, urgentAlways(1), urgentAlways(3), urgentAlwaysWorks,
      nowAsks(at), longest, shortest, sameTimes, usualLock, usualUnlock, changeAfterUnlock, locksAt,
      unlocksAt, reminder, beforeYouSleep(30),
      minutesBefore(10),
      wouldLock(at, to: at),
      urgentIsFree, unlocksAfterUnlock, neverLock,
    ]
    let labels = [
      lockingIsOff, nothingLocks, onlyHome, noLockTonight, night, weekdays, lock, unlock, weekend,
      same, hourLater("1\u{a0}hour"), apps, andMore(2),
      alwaysOpen, noneYet, unlocksAllowed, aWeek(3), noLimit, on, off, otherWays,
      beforeSleep, atATime, staysTheSame, lockTime, unlockTime, vibrate, self.note,
    ]
    return dayLockLines + headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + texts.map { Line($0, .text) } + labels.map { Line($0, .label) }
  }
}
