import Foundation
import Promises
import Words

/// The pages that open from tonight.
extension TonightWords {
  var lockQuestion: Phrase { "Lock your apps now?".phrase }
  func swipe(_ apps: Int, until: String) -> Phrase {
    let count = apps == 0 ? "Your apps" : Format.apps(apps)
    return "\(count), until \(until). Swipe the light down, or tap the button.".phrase
  }
  var letGo: Phrase { "Let go to lock.".phrase }
  var alreadyLocked: Phrase { "Your apps are already locked.".phrase }
  func theyUnlock(_ at: String) -> Phrase { "They unlock at \(at).".phrase }
  var notYet: Phrase { "It’s too early to lock.".phrase }
  func locksAt(_ at: String) -> Phrase { "Apps lock at \(at).".phrase }
  var nothingWillLock: Phrase { "Nothing will lock.".phrase }

  var goodnight: Phrase { "Goodnight.".phrase }
  func lockedUntil(_ at: String) -> Phrase { "Apps locked until \(at).".phrase }
  var tapToClose: Phrase { "Tap anywhere to close".phrase }
  var notLocked: Phrase { "Not locked".phrase }
  var arentLocked: Phrase { "Your apps aren’t locked.".phrase }

  func wouldLock(_ unlock: String) -> Phrase { "Apps would lock now, until \(unlock).".phrase }

  var lockedEarly: Phrase { "You locked your apps early.".phrase }
  func unlockUntil(_ at: String) -> Phrase { "Unlock until \(at)".phrase }
  func planUnreadable(stillLockingAt at: String?) -> Phrase {
    let cannot = "Your plan can’t be read right now."
    return (at.map { "\(cannot) Your apps still lock at \($0)." } ?? cannot).phrase
  }
  var theyStayOpen: Phrase { "They stay open.".phrase }
  var tooLateToMove: Phrase { "It’s too late to move tonight’s lock.".phrase }
  var lockTimeHasPassed: Phrase { "Your lock time has passed.".phrase }
  var afterAMinute: Phrase { "After 1\u{a0}minute. Doesn’t use one up".phrase }
  var unlocksNow: Phrase { "Unlocks now, for 5\u{a0}minutes".phrase }

  var whatHappens: Phrase { "Here’s what will happen, and why.".phrase }
  var appsUnlock: Phrase { "Apps unlock".phrase }
  var alarmAndUnlock: Phrase { "Alarm, and apps unlock".phrase }
  var usualLockTime: Phrase { "Your usual lock time".phrase }
  var usualWaking: Phrase { "Your usual wake-up time".phrase }
  func backTo(_ at: String) -> Phrase { "Back to \(at)".phrase }
  func haveSomething(_ at: String) -> Phrase { "You have something at \(at)".phrase }
  var chosenLater: Phrase { "Later tonight, as you chose".phrase }
  var youLockedEarly: Phrase { "You locked early".phrase }
  func turningIn(_ friend: String?) -> Phrase {
    "Turning in with \(friend ?? "a friend")".phrase
  }
  var forEarlyStart: Phrase { "Earlier, for your early start".phrase }
  var forLateEvent: Phrase { "Later, for your late event".phrase }
  var forClocks: Phrase { "Earlier, before the clocks change".phrase }
  var changedTonight: Phrase { "Changed for tonight".phrase }
  var noLockTonight: Phrase { "No lock tonight".phrase }
  var youSkipped: Phrase { "You skipped it".phrase }
  var useUsual: Phrase { "Use my usual times tonight".phrase }
  var laterOrSkip: Phrase { "Lock later, or skip tonight".phrase }

  var laterQuestion: Phrase { "Lock later tonight?".phrase }
  func later(_ minutes: Int) -> Phrase { "\(Format.minutes(minutes)) later".phrase }
  func appsLockAt(_ at: String) -> Phrase { "Apps lock at \(at)".phrase }
  var chooseATime: Phrase { "Choose a time".phrase }
  var upToTwoHours: Phrase { "Up to 2\u{a0}hours later".phrase }
  func noLockUntil(_ day: String, _ at: String) -> Phrase {
    "No lock until \(day) at \(at)".phrase
  }
  var skipBeforeLockTime: Phrase { "You can skip before your lock time.".phrase }
  var lockTimeName: Phrase { "Lock".phrase }

  var skipQuestion: Phrase { "Skip tonight’s lock?".phrase }
  func stayUnlockedUntil(_ day: String, _ at: String) -> String {
    "Your apps stay unlocked until \(day) at \(at)."
  }
  var nothingElseLocks: String { "Nothing else is set to lock." }
  func alarmRings(_ at: String) -> String { "Your alarm still rings at \(at)." }
  var keepTonight: Phrase { "Keep tonight’s lock".phrase }
}
