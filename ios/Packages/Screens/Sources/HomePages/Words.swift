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

  var until: (String) -> Phrase { { "Until \($0)".phrase } }
  func nextNight(_ day: String, until: String) -> Phrase {
    "\(day.capitalizedFirst), until \(until)".phrase
  }
  var notLockedYet: Phrase { "Not locked yet.".phrase }
  var appsAreUnlocked: Phrase { "Your apps are unlocked.".phrase }
  var youSlept: Phrase { "You slept".phrase }
  func span(_ from: String, _ to: String) -> Phrase { "\(from) to \(to)".phrase }
  /// As the widget writes a night's length.
  func slept(_ minutes: Int) -> Phrase {
    let glue = "\u{a0}"
    return "\(minutes / 60)\(glue)h \(minutes % 60)\(glue)min".phrase
  }
  var goOutsideBy: Phrase { "Go outside by".phrase }
  var goOutside: Phrase { "Go outside".phrase }
  var openTheCurtains: Phrase { "Open the curtains".phrase }
  var onceItsLight: Phrase { "once it’s light".phrase }
  var imOutside: Phrase { "I’m outside".phrase }
  var lastCoffeeBy: Phrase { "Last coffee by".phrase }
  var nextCoffeeBy: Phrase { "Next, last coffee by".phrase }
  var outsideDone: Phrase { "You’ve been in daylight. That line is done.".phrase }
  var freeTimeUntil: Phrase { "Free time until".phrase }
  var addFreeTime: Phrase { "Add free time".phrase }
  var endFreeTime: Phrase { "End free time".phrase }
  var today: Phrase { "Today".phrase }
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
  func lockNamed(_ name: String) -> Phrase { "\(name) lock".phrase }
  func hours(_ range: String, weekdays: Set<Int>, in calendar: Calendar) -> Phrase {
    switch weekdays {
    case Set(1...7): return range.phrase
    case [2, 3, 4, 5, 6]: return "Weekdays, \(range)".phrase
    default:
      let names = calendar.shortStandaloneWeekdaySymbols
      let days = weekdays.sorted().filter { (1...7).contains($0) }.map { names[$0 - 1] }
      return "\(days.joined(separator: ", ")), \(range)".phrase
    }
  }
  var turnBackOn: Phrase { "Turn \(name) back on".phrase }
  var startsAgain: Phrase { "\(name) starts again".phrase }
  var wontLockTonight: Phrase { "Your apps won’t lock tonight.".phrase }
  var turnOnAndLock: Phrase { "Turn on and lock now".phrase }
  var onlyHome: Phrase { "Apps lock only at home".phrase }
  var imIll: Phrase { "I’m ill".phrase }
  var notNow: Phrase { "Not now".phrase }
  var notTonight: Phrase { "Not tonight".phrase }

  func lockNowSpoken(_ unlock: String) -> Phrase {
    Phrase("Lock apps now", spoken: "Lock apps now. They unlock at \(unlock).")
  }
  var undo: Phrase { "Undo".phrase }
  var imUp: Phrase { "I’m up".phrase }
  func andMore(_ count: Int) -> Phrase { "and \(count) more".phrase }
  var untilTonight: Phrase { "Unlocks until tonight".phrase }
  func minutesBeforeTheLock(_ minutes: Int) -> Phrase {
    "\(minutes) minute\(minutes == 1 ? "" : "s") before the lock".phrase
  }
  var nowOrInAMinute: Phrase { "Now if urgent, or in 1\u{a0}minute".phrase }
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

  func appsLock(_ count: Int) -> Phrase {
    switch count {
    case 0: "Apps lock".phrase
    case 1: "\(Format.apps(1)) locks".phrase
    default: "\(Format.apps(count)) lock".phrase
    }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
  var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
