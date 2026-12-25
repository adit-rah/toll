import Foundation
import Promises

/// From the lock to the unlock: two things to do, both low, and no times to work out.
extension Screen {
  mutating func locked(_ locked: Locked) {
    lockedHeadline()
    if let until = locked.undoUntil, until > now.now, !state.justSent("undo", now) {
      parts.append(.undo(id: "undo", words.undo, until: until))
    }
    waitingNote()
    var choices = [
      Choice("sleep-help", shared.iCantSleep, detail: shared.seeWhatCanHelp),
      Choice("unlock", shared.unlockMyApps, detail: words.nowOrInAMinute),
    ]
    if locked.morning, !state.justSent("im-up", now) {
      choices.append(Choice("im-up", words.imUp, detail: words.untilTonight))
    }
    parts.append(.choices(id: "night", choices, chosen: [], many: false))
  }

  mutating func waiting(_ opens: Date) {
    lockedHeadline()
    parts.append(.countdown(words.unlockIn, until: opens))
    waitingNote()
    main = button("keep", shared.keepThemLocked)
  }

  mutating func unlocked(_ again: Date) {
    if now.lock.hasNoTimerToLock {
      headline(words.yourApps, words.unlockedValue, words.openToLockAgain)
    } else if case .unlocked(locksAgain: nil, _) = now.lock.outlook {
      headline(words.yourApps, words.unlockedValue, words.theyStayOpen)
    } else {
      headline(words.yourApps, words.unlockedValue)
      parts.append(.countdown(words.locksAgainIn, until: again))
    }
    waitingNote()
    main = button("again", words.lockThemAgain)
  }

  private mutating func lockedHeadline() {
    let until = now.lock.span.map { Phrase(now.clock($0.unlock)) }
    headline(
      shared.appsLockedUntil, until ?? words.paused, shared.callsStillWork, locked: true)
  }

  private mutating func waitingNote() {
    switch now.lock.waiting {
    case .newTimes: parts.append(.note(words.newTimesTomorrow))
    case .pause: parts.append(.note(words.pauseAtUnlock))
    case nil: break
    }
  }
}
