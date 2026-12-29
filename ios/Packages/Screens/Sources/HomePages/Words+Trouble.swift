import Foundation
import Promises
import Words

/// When something is off, and why the lock said no.
extension TonightWords {
  var lockingIsOff: Phrase { "Locking is off".phrase }
  var nothingLocks: Phrase { "Nothing locks yet".phrase }
  func wontLock(_ apps: Int) -> Phrase {
    switch apps {
    case 0: "Your apps won’t lock tonight.".phrase
    case 1: "\(Format.apps(1)) won’t lock tonight.".phrase
    default: "\(Format.apps(apps)) won’t lock tonight.".phrase
    }
  }
  var iPhoneTurnedOff: Phrase { "iPhone turned off access".phrase }
  var turnAccessBackOn: Phrase { "Turn access back on".phrase }
  var accessIsOff: Phrase { "Screen Time access is off".phrase }
  var turnOnAccess: Phrase { "Turn on access".phrase }
  var appsAreGone: Phrase { "Your chosen apps are gone".phrase }
  var chooseAgain: Phrase { "Choose your apps again.".phrase }
  var timesRefused: Phrase { "iPhone didn’t take the lock times".phrase }
  var tryAgain: Phrase { "Try again".phrase }
  var cannotRead: Phrase { "Your lock settings can’t be read".phrase }
  var cannotReadLock: Phrase { "\(name) can’t read your lock.".phrase }
  var appsAreLocked: Phrase { "Your apps are locked".phrase }
  var lockedValue: Phrase { "Locked".phrase }
  func stillLocks(_ at: String) -> Phrase { "Your apps still lock \(at).".phrase }
  func nextLockAt(_ at: String) -> Phrase { "Next lock \(at).".phrase }
  func locksAt(_ lock: String, _ at: String) -> Phrase {
    "\(lock.isEmpty ? "Apps lock" : "\(lock) locks") \(at).".phrase
  }
  func untilLock(_ lock: String, _ at: String) -> Phrase {
    "Until \(lock.isEmpty ? "the next lock" : "\(lock) locks") \(at)".phrase
  }
  func staysShut(_ lock: String, until: String) -> Phrase {
    "\(lock) stays locked until \(until)".phrase
  }
  var newTimesAfterUnlock: Phrase { "New times start after apps unlock.".phrase }
  func nearlyUnlock(next: String?) -> Phrase {
    let after = next.map { " Next lock \($0)." } ?? ""
    return "It’s nearly time to unlock.\(after)".phrase
  }
  var noApps: Phrase { "You haven’t chosen any apps".phrase }
  var noTimes: Phrase { "No lock times yet".phrase }
  var chooseWhen: Phrase { "Choose when apps lock.".phrase }
  var setTimes: Phrase { "Set the times".phrase }

  var unlockedNow: Phrase { "Your apps are unlocked".phrase }
  func shouldHaveUnlocked(_ at: String) -> Phrase {
    "They should have unlocked at \(at).".phrase
  }
  var nextTime: Phrase { "What to do next time".phrase }
  func eitherUnlocks(_ at: String) -> Phrase {
    "Open \(name), or tap any button on a locked app. Either one unlocks your apps after \(at)."
      .phrase
  }
  var tellUs: Phrase { "Tell us about it".phrase }
  var lockedLate: Phrase { "Last night, apps locked at".phrase }
  func minutesLate(_ minutes: Int) -> Phrase { "That’s \(Format.minutes(minutes)) late.".phrase }
  var whatWeKnow: Phrase { "What we know".phrase }
  func inUse(_ at: String) -> Phrase {
    "Your phone was in use at \(at), and the lock didn’t start.".phrase
  }
  var lastNight: Phrase { "Last night".phrase }
  var noLock: Phrase { "No lock".phrase }
  func wereDue(_ at: String) -> Phrase { "Apps were due to lock at \(at).".phrase }

  /// For whichever page is open when the lock says no after all.
  @Sendable public static func lateRefusal(_ now: Snapshot) -> Phrase? {
    now.facts.value(.lockRefusedLate, at: now.now).map(TonightWords().refusal)
  }

  public func refusal(_ refusal: LockAnswer.Refusal) -> Phrase {
    switch refusal {
    case .tooEarly:
      "It’s too early to lock. You can lock from 6\u{a0}hours before your lock time."
        .phrase
    case .tooLate: "That time has passed.".phrase
    case .alreadyLocked: "Your apps are already locked.".phrase
    case .notLocked: "Your apps aren’t locked.".phrase
    case .tooMuchLater: "That’s the latest tonight. You can still skip.".phrase
    case .nothingToUndo: "It’s past your lock time, so your apps stay locked.".phrase
    case .noUnlocksLeft: "No unlocks left this week. “It’s urgent” still works.".phrase
    case .timerRefused: "iPhone wouldn’t set the timer, so nothing unlocked.".phrase
    case .tooManyLockTimes: "iPhone can’t keep that many lock times.".phrase
    case .tooLong: "A lock can be 14\u{a0}hours at most.".phrase
    case .tooShort: "A lock has to be 15\u{a0}minutes or more.".phrase
    case .notSetUp: "Choose your apps and lock times first.".phrase
    case .notDone: "That didn’t go through. Try it again.".phrase
    case .readOnly: "A newer \(name) saved this. Update it to change anything.".phrase
    }
  }
}
