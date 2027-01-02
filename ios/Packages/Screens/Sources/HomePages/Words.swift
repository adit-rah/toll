import Foundation
import Promises
import Words

/// What home and the pages of tonight say. Pictures' words are letter for letter.
public struct TonightWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // MARK: Home

  func nextNight(_ day: String, until: String) -> Phrase {
    "\(day.capitalizedFirst), until \(until)".phrase
  }
  var notLockedYet: Phrase { "Not locked yet.".phrase }
  var appsAreUnlocked: Phrase { "Your apps are unlocked.".phrase }
  /// Over the lock time on the first evening, so nobody looks for a step they missed.
  var allSet: Phrase { "You’re all set. Apps lock at".phrase }
  var chooseAnotherView: Phrase { "Choose another view".phrase }
  var youSlept: Phrase { "You slept".phrase }
  func span(_ from: String, _ to: String) -> Phrase { "\(from) to \(to)".phrase }
  /// As the widget writes a night's length.
  func slept(_ minutes: Int) -> Phrase {
    let glue = "\u{a0}"
    return "\(minutes / 60)\(glue)h \(minutes % 60)\(glue)min".phrase
  }
  var goOutsideOnceLight: Phrase { "Go outside once it’s light".phrase }
  var openTheCurtains: Phrase { "Open the curtains".phrase }
  var outsideDone: Phrase { "You’ve been in daylight. That line is done.".phrase }
  /// While something is going on, in place of its time.
  var now: Phrase { "Now".phrase }
  /// The time above it says which half of the day.
  func freeTimeUntil(_ at: String) -> Phrase {
    Phrase(
      "Free time until \(at.split(separator: "\u{a0}").first ?? "")",
      spoken: "Free time until \(at)")
  }
  func left(minutes total: Int) -> Phrase {
    let (hours, minutes) = (total / 60, total % 60)
    if hours == 0 {
      return Phrase("\(minutes)\u{a0}min left", spoken: "\(Format.minutes(minutes)) left")
    }
    if minutes == 0 {
      return Phrase("\(hours)\u{a0}h left", spoken: "\(Format.hours(hours)) left")
    }
    return Phrase(
      "\(Format.hoursAndMinutes(total)) left",
      spoken: "\(Format.hours(hours)) \(Format.minutes(minutes)) left")
  }
  /// The line under the big time, for VoiceOver with what a tap on the two opens.
  func thenOpensTonight(_ line: Phrase) -> Phrase {
    Phrase(
      line.text, spoken: "\(line.voice). Opens what will happen tonight, and why", large: line.large
    )
  }
  func tasks(_ count: Int) -> Phrase { Format.count(count, "task").phrase }
  var today: Phrase { "Today".phrase }
  var nothingForToday: Phrase { "Nothing here now".phrase }
  var keepForTomorrow: Phrase { "Keep for tomorrow".phrase }
  var aFullWeek: Phrase { "A full week".phrase }
  func longDays(_ count: Int) -> Phrase {
    "\(count) long days in your calendar. Your apps still lock. Everything else waits until\u{a0}Monday."
      .phrase
  }
  var dontWait: Phrase { "Don’t wait".phrase }
  var ok: Phrase { "OK".phrase }

  func nextLock(_ day: String) -> Phrase { "Next lock, \(day)".phrase }
  var unlockedTonight: Phrase { "Your apps stay unlocked tonight.".phrase }
  var alarmStillRings: Phrase { "Your alarm still rings".phrase }
  func lockAfterAll(_ at: String) -> Phrase { "Lock at \(at) after all".phrase }

  var pausedUntil: Phrase { "\(name) is paused until".phrase }
  var locking: Phrase { "Locking".phrase }
  var paused: Phrase { "Paused".phrase }
  var untilTurnedOn: Phrase { "Until you turn it back on.".phrase }
  var turnBackOn: Phrase { "Turn \(name) back on".phrase }
  var startsAgain: Phrase { "\(name) starts again".phrase }
  var wontLockTonight: Phrase { "Your apps won’t lock tonight.".phrase }
  var turnOnAndLock: Phrase { "Turn on and lock now".phrase }
  var onlyHome: Phrase { "Apps lock only at home".phrase }
  var imIll: Phrase { "I’m ill".phrase }
  var notNow: Phrase { "Not now".phrase }
  var notTonight: Phrase { "Not tonight".phrase }

  func lockNowSpoken(_ unlock: String) -> Phrase {
    Phrase("Lock now", spoken: "Lock now. Apps unlock at \(unlock).")
  }
  var lockLater: Phrase { "Lock later".phrase }
  var undo: Phrase { "Undo".phrase }
  var imUp: Phrase { "I’m up".phrase }
  var untilTonight: Phrase { "Unlocks your apps until tonight".phrase }
  var rightAwayIfUrgent: Phrase { "Right away if it’s urgent".phrase }
  var unlockIn: Phrase { "Your apps unlock in".phrase }
  var locksAgainIn: Phrase { "They lock again in".phrase }
  var yourApps: Phrase { "Your apps are".phrase }
  var unlockedValue: Phrase { "Unlocked".phrase }
  var openToLockAgain: Phrase { "Open \(name) to lock them again.".phrase }
  var lockThemAgain: Phrase { "Lock them again now".phrase }
  var newTimesTomorrow: Phrase { "New times start tomorrow.".phrase }
  var pauseAtUnlock: Phrase { "The pause starts when apps unlock.".phrase }
  func daytimeOn(_ lock: String, until: String) -> Phrase {
    "\(lock) is on until \(until).".phrase
  }

  var appsLock: Phrase { "Apps lock".phrase }
  func keep(_ at: String) -> Phrase { "Keep \(at)".phrase }
  func appsLock(_ count: Int) -> Phrase {
    switch count {
    case 0: appsLock
    case 1: "\(Format.apps(1)) locks".phrase
    default: "\(Format.apps(count)) lock".phrase
    }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
  var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
