import Foundation
import Promises
import Words

/// What the lock's settings say. Pictures' words are letter for letter.
public struct LockSettingsWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // MARK: Locked apps
  var lockedApps: Phrase { "Locked apps".phrase }
  var night: Phrase { "Night".phrase }
  var addAnother: Phrase { "Add another lock".phrase }
  var callsAlwaysWork: Phrase { "Phone calls always work.".phrase }
  var weekdays: Phrase { "weekdays".phrase }
  func later(_ length: String) -> String { "\(length) later on Friday and Saturday" }
  func otherWeekend(_ range: String) -> String { "\(range) on Friday and Saturday" }

  // MARK: Night lock
  var nightLock: Phrase { "Night lock".phrase }
  func locks(_ apps: Int, from: String, to: String) -> Phrase {
    let these = apps == 1 ? "locks" : "lock"
    return "\(Format.apps(apps)) \(these) from \(from) to \(to).".phrase
  }
  func lockedUntil(_ at: String) -> Phrase {
    "Apps locked until \(at). Changes start tomorrow.".phrase
  }
  var notLockedYet: Phrase { "Not locked yet.".phrase }
  var appsAreUnlocked: Phrase { "Your apps are unlocked.".phrase }
  var lockingIsOff: Phrase { "Locking is off".phrase }
  var nothingLocks: Phrase { "Nothing locks yet".phrase }
  var paused: Phrase { "Locking is paused.".phrase }
  var onlyHome: Phrase { "Apps lock only at home".phrase }
  var noLockTonight: Phrase { "No lock tonight".phrase }
  /// Why there's no lock coming, in place of its times.
  func wontLock(_ why: LockOutlook.Why) -> Phrase {
    switch why {
    case .paused: paused
    case .away: onlyHome
    case .skipped: noLockTonight
    case .noApps, .noTimes: nothingLocks
    case .accessOff, .appsGone, .timersRefused, .cantTell: lockingIsOff
    }
  }
  var startTomorrow: Phrase { "New times start tomorrow.".phrase }
  var appsAfterUnlock: Phrase { "You can change which apps lock after they unlock.".phrase }
  var reminder: Phrase { "Reminder".phrase }
  var locksAt: Phrase { "Locks at".phrase }
  var unlocksAt: Phrase { "Unlocks at".phrase }
  func beforeYouSleep(_ minutes: Int) -> Phrase { "\(minutes)\u{a0}min before you sleep".phrase }
  func minutesBefore(_ minutes: Int) -> Phrase { "\(minutes)\u{a0}min before".phrase }
  var lock: Phrase { "Lock".phrase }
  var unlock: Phrase { "Unlock".phrase }
  var weekend: Phrase { "Friday and Saturday".phrase }
  var same: Phrase { "The same".phrase }
  func hourLater(_ length: String) -> Phrase { "\(length) later".phrase }
  var apps: Phrase { "Apps".phrase }
  func andMore(_ count: Int) -> Phrase { "and \(count) more".phrase }
  var noneYet: Phrase { "None yet.".phrase }
  var alwaysOpen: Phrase { "Always open".phrase }
  var unlocksAllowed: Phrase { "Unlocks allowed".phrase }
  func aWeek(_ count: Int) -> Phrase { "\(count) a week".phrase }
  var noLimit: Phrase { "No limit".phrase }
  var on: Phrase { "On".phrase }
  var off: Phrase { "Off".phrase }
  var vibrate: Phrase { "Vibrate when apps lock".phrase }
  var note: Phrase { "Play a note when apps lock".phrase }
  var otherWays: Phrase { "Other ways to lock".phrase }
  func urgentAlways(_ after: Int) -> Phrase {
    let unlocks = Format.count(after, "unlock")
    return "“It’s urgent” always works, even after \(unlocks).".phrase
  }
  var urgentAlwaysWorks: Phrase { "“It’s urgent” always works.".phrase }

  // MARK: Times
  var whenToLock: Phrase { "When should apps lock?".phrase }
  var weekendTimes: Phrase { "Friday and Saturday".phrase }
  var beforeSleep: Phrase { "30 minutes before sleep".phrase }
  func nowAsks(_ at: String) -> Phrase { "\(at) now. \(name) asks before changing it".phrase }
  var atATime: Phrase { "At a time I choose".phrase }
  var staysTheSame: Phrase { "Stays the same every night".phrase }
  var lockTime: Phrase { "Lock time".phrase }
  var unlockTime: Phrase { "Unlock time".phrase }
  var weekendDiffers: Phrase { "Friday and Saturday are different".phrase }
  var longest: Phrase { "A lock can be 14 hours at most.".phrase }
  var usualLock: Phrase { "Usual lock".phrase }
  var usualUnlock: Phrase { "Usual unlock".phrase }
  var shortest: Phrase { "A lock has to be 15\u{a0}minutes or more.".phrase }
  var sameTimes: Phrase { "Pick two different times.".phrase }
  var changeAfterUnlock: Phrase { "You can change the times after apps unlock.".phrase }
  func wouldLock(_ lock: String, to unlock: String) -> Phrase {
    "Apps would lock from \(lock) to \(unlock).".phrase
  }

  // MARK: Unlocks and always open
  var howMany: Phrase { "How many unlocks a week?".phrase }
  var urgentIsFree: Phrase { "“It’s urgent” always works and doesn’t use one up.".phrase }
  var unlocksAfterUnlock: Phrase { "Change this after apps unlock.".phrase }
  var neverLock: Phrase {
    "These apps never lock, even inside a group you’ve locked.".phrase
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
