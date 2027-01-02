import Foundation
import Promises
import Words

/// Every sentence, in every form it takes, so a test can read them all.
extension TonightWords {
  public var lines: [Line] {
    headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + texts.map { Line($0, .text) } + labels.map { Line($0, .label) }
  }

  private var headlines: [Phrase] {
    [
      lockQuestion, goodnight, lockedEarly, laterQuestion, skipQuestion, notLocked,
      alreadyLocked, notYet, nothingWillLock, lockingIsOff, nothingLocks, skipBeforeLockTime,
      nothingForToday,
    ]
  }

  private var buttons: [Phrase] {
    [
      lockAfterAll("12:05\u{a0}am"), turnOnAndLock, turnBackOn, startsAgain,
      wontLockTonight,
      lockNowSpoken("7:00\u{a0}am"), lockLater, keep("11:10\u{a0}pm"), undo, lockThemAgain,
      turnAccessBackOn, turnOnAccess,
      tryAgain, setTimes, tellUs, tapToClose, useUsual, laterOrSkip, keepTonight, keepForTomorrow,
      ok, dontWait,
    ]
  }

  private var texts: [Phrase] {
    let at = "12:05\u{a0}am"
    let refusals: [LockAnswer.Refusal] = [
      .tooEarly, .tooLate, .alreadyLocked, .notLocked, .tooMuchLater, .nothingToUndo,
      .noUnlocksLeft, .timerRefused, .tooManyLockTimes, .tooLong, .tooShort, .notSetUp, .readOnly,
    ]
    return refusals.map(refusal) + [
      lockFrom,
      nextNight("tomorrow", until: at), notLockedYet, appsAreUnlocked,
      unlockedTonight, untilTurnedOn, unlockIn, locksAgainIn, openToLockAgain, newTimesTomorrow,
      pauseAtUnlock, daytimeOn("Study", until: at), wontLock(0), wontLock(1), wontLock(6),
      chooseAgain, chooseWhen, shouldHaveUnlocked(at), eitherUnlocks(at), minutesLate(1),
      minutesLate(14), inUse(at), wereDue(at), count(0, until: at), count(1, until: at),
      count(6, until: at), longDays(4), outsideDone, theyUnlock(at), locksAt(at),
      lockedUntil(at), arentLocked,
      wouldLock(at), whatHappens, stayUnlockedUntil("tomorrow", at).phrase,
      alarmRings(at).phrase,
    ]
  }

  private var labels: [Phrase] {
    let at = "12:05\u{a0}am"
    return [
      allSet, chooseAnotherView, youSlept, span(at, at), slept(433), goOutsideOnceLight,
      openTheCurtains, freeTimeUntil(at),
      now,
      left(minutes: 175), thenOpensTonight(left(minutes: 175)), left(minutes: 25),
      left(minutes: 120), left(minutes: 1),
      tasks(1),
      tasks(3), today, aFullWeek,
      nextLock("tomorrow"), alarmStillRings, pausedUntil, locking, paused,
      onlyHome, notNow, notTonight, imUp, untilTonight,
      rightAwayIfUrgent,
      yourApps,
      unlockedValue,
      appsLock(0), appsLock(1), appsLock(6), iPhoneTurnedOff, accessIsOff, appsAreGone,
      timesRefused, cannotRead, noApps, noTimes, unlockedNow, nextTime, lockedLate, whatWeKnow,
      lastNight, noLock, unlockUntil(at), theyStayOpen, cannotReadLock, lockedValue, appsAreLocked,
      stillLocks(at),
      nextLockAt(at), staysShut("Study", until: at), untilLock("Study", at),
      newTimesAfterUnlock,
      nearlyUnlock(next: at), tooLateToMove, lockTimeHasPassed,
      afterAMinute, unlocksNow, appsUnlock, alarmAndUnlock,
      usualLockTime, usualWaking, backTo(at), chosenLater, youLockedEarly, turningIn(nil),
      turningIn("Sam"), forEarlyStart, forLateEvent, forClocks, changedTonight, noLockTonight,
      haveSomething(at), later(10), atTime(at), chooseATime, upToTwoHours,
      lockTimeName,
    ]
  }
}
