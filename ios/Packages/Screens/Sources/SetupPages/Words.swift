import Foundation
import Promises
import Words

/// Every sentence of setup. Those about health are in `Words+Health`.
struct SetupWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }

  func step(_ number: Int, of all: Int) -> Phrase { "\(number) of \(all)".phrase }

  // Welcome, and when they sleep.
  var planThatFits: Phrase { "A sleep plan that fits you.".phrase }
  var whatItDoes: Phrase {
    ("\(name) plans your evening around your sleep and locks the apps that keep you up. "
      + "You can still unlock them.").phrase
  }
  /// The only line about age in the app.
  var oldEnough: Phrase { "By continuing, you confirm you’re 18 or older.".phrase }
  var whenDoYouSleep: Phrase { "When do you usually sleep?".phrase }
  var useHealth: Phrase { "Use Apple Health".phrase }
  var healthCanFill: Phrase {
    "\(name) can fill this in from Apple Health. It stays on your iPhone.".phrase
  }
  var setItMyself: Phrase { "Set it myself".phrase }
  var enterTimes: Phrase { "Enter my times".phrase }

  // What keeps them up.
  var whatKeepsYouUp: Phrase { "What keeps you up?".phrase }
  var nothingElse: Phrase { "Just lock my apps".phrase }

  func keptUp(by reason: KeptUpBy) -> Phrase {
    switch reason {
    case .losesTrack: "I lose track of time on my phone".phrase
    case .onlyFreeTime: "It’s my only free time".phrase
    case .cantStopThinking: "I can’t stop thinking".phrase
    case .notSleepyYet: "I’m not sleepy until late".phrase
    case .troubleSleeping: "I have trouble sleeping".phrase
    case .scheduleChanges: "My schedule changes".phrase
    }
  }

  // Just the lock.
  var justTheLock: Phrase { "Just the lock".phrase }
  var leavesSleepAlone: Phrase {
    "\(name) locks your apps at the times you choose, and leaves your sleep alone.".phrase
  }
  var noPlan: Phrase { "No plan, suggestions or questions".phrase }
  var noSleepTimes: Phrase { "No sleep times or alarms".phrase }
  var urgentStillWorks: Phrase { "“It’s urgent” still works at any hour".phrase }
  var useJustTheLock: Phrase { "Use just the lock".phrase }
  var keepWholePlan: Phrase { "Keep the whole plan".phrase }

  // Times.
  var usuallySleep: Phrase {
    Phrase("This is when\nyou usually sleep.", spoken: "This is when you usually sleep.")
  }
  func fromHealth(nights: Int) -> Phrase {
    "From your last \(Format.nights(nights)) in Apple Health.".phrase
  }
  var probablySleep: Phrase { "You probably sleep around these times.".phrase }
  /// The chart of nights, read out.
  func sleptAround(_ times: SleepTimes) -> Phrase {
    ("\(shared.fallAsleep.text) \(Format.time(times.asleep)). "
      + "\(shared.wakeUp.text) \(Format.time(times.awake)).").phrase
  }
  var fromSteps: Phrase {
    "From when your steps stop and start. You may fall asleep later than this.".phrase
  }
  var changeItLater: Phrase { "You can change it later.".phrase }
  var weekendsDiffer: Phrase { "My weekends are different".phrase }
  func locksBefore(_ lock: TimeOfDay, by minutes: Int) -> Phrase {
    "Apps will lock at \(Format.time(lock)), \(Format.minutes(minutes)) before.".phrase
  }
  func locks(_ lock: TimeOfDay) -> Phrase { "Apps will lock at \(Format.time(lock)).".phrase }
  func locksBeforeSleep(_ lock: TimeOfDay, by minutes: Int) -> Phrase {
    Phrase(
      "Apps lock \(minutes)\u{a0}min before you sleep, at \(Format.time(lock)).",
      spoken: "Apps lock \(Format.minutes(minutes)) before you sleep, at \(Format.time(lock)).")
  }
  func locksBefore(by minutes: Int) -> Phrase {
    "Apps will lock \(Format.minutes(minutes)) before.".phrase
  }
  var usualTimes: Phrase { "Your usual times".phrase }
  func locksAndUnlocks(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> Phrase {
    "Apps will lock at \(Format.time(lock)) and unlock at \(Format.time(unlock)).".phrase
  }
  func wouldLockAt(_ time: TimeOfDay) -> Phrase {
    "Your apps would lock at \(Format.time(time)).".phrase
  }
  var roughAfterHealth: Phrase {
    "Apple Health couldn’t fill this in. A rough time is fine.".phrase
  }
  var examples: Phrase { "These times are examples. Change them to yours.".phrase }
  var examplesAfterHealth: Phrase {
    "Apple Health couldn’t fill this in. Change these examples to your times.".phrase
  }
  var weeknights: Phrase { "Sunday to Thursday".phrase }
  var weekend: Phrase { "Friday and Saturday".phrase }
  var sameEveryDay: Phrase { "Same every day".phrase }
  var whenIntoBed: Phrase { "When do you usually get into bed?".phrase }
  func locksBeforeThat(by minutes: Int) -> Phrase {
    "Apps will lock \(Format.minutes(minutes)) before that.".phrase
  }
  var intoBed: Phrase { "Into bed".phrase }
  var earlier: Phrase { "Earlier".phrase }
  var later: Phrase { "Later".phrase }
  var whenToLock: Phrase { "When should apps lock?".phrase }
  func tooManyTimes(_ most: Int) -> Phrase {
    "iPhone can keep \(most) different lock times. Make some nights the same.".phrase
  }
  var lock: Phrase { "Lock".phrase }
  var unlock: Phrase { "Unlock".phrase }
  /// By its number, 1 is Sunday. The first of January 2001 was a Monday.
  func evening(_ day: Int) -> Phrase {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let date = Date(timeIntervalSinceReferenceDate: Double(day - 2) * 86_400)
    return Format.weekday(date, in: calendar).phrase
  }

  // Which apps.
  var whichApps: Phrase { "Choose which apps to lock.".phrase }
  var leaveOut: Phrase {
    ("Leave out any you need at night, such as messages, maps, health or safety apps. "
      + "Messages in a locked app may not reach you.").phrase
  }
  /// Under it, in small words: what the button brings up before the list.
  var asksFirst: Phrase { "iPhone asks for Screen Time access first.".phrase }
  /// In its place once they've said yes, so the tap is seen to have worked.
  var screenTimeIsOn: Phrase { "Screen Time is on".phrase }
  var cantLockYet: Phrase { "\(name) can’t lock apps yet.".phrase }
  var turnOnScreenTime: Phrase {
    "Turn on Screen Time access to use app locking. Your plan works without it.".phrase
  }
  var turnOnAccess: Phrase { "Turn on access".phrase }
  var withoutLocking: Phrase { "Continue without locking".phrase }

  // A window and the widget.
  var chooseWindow: Phrase { "Choose your window.".phrase }
  var viewBehind: Phrase { "It’s the view behind your evening.\nMore are in Settings.".phrase }
  func use(_ window: Phrase) -> Phrase { "Use \(window.text)".phrase }
  var addToHomeScreen: Phrase { "Add \(name) to your Home Screen.".phrase }
  var seeAndLock: Phrase {
    "See tonight’s times and lock your apps without opening \(name).".phrase
  }
  var showMeHow: Phrase { "Show me how".phrase }
  var skipForNow: Phrase { "Skip for now".phrase }
  var addWidget: Phrase { "Add the widget".phrase }
  var addTheWidget: Phrase { "Add the widget.".phrase }
  var wheneverYouLook: Phrase { "Then tonight’s times are there whenever you look.".phrase }
  var touchAndHold: Phrase { "Touch and hold an empty part of your Home Screen.".phrase }
  var tapEdit: Phrase { "Tap Edit, then Add Widget.".phrase }
  var searchForIt: Phrase { "Search for \(name) and choose the wide one.".phrase }

  var lines: [Line] {
    let headlines = [
      planThatFits, whenDoYouSleep, whatKeepsYouUp, justTheLock, usuallySleep, probablySleep,
      usualTimes, whenIntoBed, whenToLock, whichApps, cantLockYet, chooseWindow,
      addToHomeScreen, addTheWidget,
    ]
    let text = [
      whatItDoes, oldEnough, seeAndLock, changeItLater, leavesSleepAlone, noPlan,
      noSleepTimes,
      urgentStillWorks, fromHealth(nights: 7), fromHealth(nights: 28), fromSteps,
      roughAfterHealth, healthCanFill, examples, examplesAfterHealth, asksFirst,
      locksAndUnlocks(TimeOfDay(0, 10), TimeOfDay(8)), wouldLockAt(TimeOfDay(11, 10)),
      locksBefore(by: 30), locksBeforeThat(by: 30), leaveOut, turnOnScreenTime, viewBehind,
      tooManyTimes(3), wheneverYouLook,
      touchAndHold, tapEdit,
      searchForIt,
    ]
    let buttons = [
      useHealth, setItMyself, enterTimes, nothingElse, useJustTheLock, keepWholePlan, sameEveryDay,
      turnOnAccess, withoutLocking, showMeHow, skipForNow,
    ]
    let labels =
      [
        step(2, of: 5), addWidget, screenTimeIsOn, weekendsDiffer, weeknights, weekend, intoBed,
        earlier,
        later, lock, unlock,
      ] + (1...7).map(evening)
    return headlines.map { Line($0, .headline) }
      + (text
      + Self.someTimes.flatMap {
        [locksBefore($0, by: 30), locksBeforeSleep($0, by: 30), locks($0)]
      }).map {
        Line($0, .text)
      }
      + (buttons + WindowID.free.compactMap(shared.windowName).map(use)).map { Line($0, .button) }
      + (labels + KeptUpBy.allCases.map(keptUp)).map { Line($0, .label) }
      + healthLines + planLines + offerLines
  }

  /// Noon, midnight and the widest.
  static let someTimes = [TimeOfDay(0), TimeOfDay(12), TimeOfDay(22, 30)]
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
