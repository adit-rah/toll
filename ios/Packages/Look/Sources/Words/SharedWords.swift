import Foundation
import Promises

/// The buttons and phrases more than one screen says. A screen's own sentences live with that screen.
public struct SharedWords: WordBook {
  public let name: AppName
  public init(name: AppName) { self.name = name }
  public init() { self.init(name: .current) }

  // Tabs.
  public var tonight: Phrase { "Tonight".phrase }
  public var sleep: Phrase { "Sleep".phrase }
  public var friends: Phrase { "Friends".phrase }
  public var settings: Phrase { "Settings".phrase }

  // Buttons.
  public var getStarted: Phrase { "Get started".phrase }
  public var continueOn: Phrase { "Continue".phrase }
  public var next: Phrase { "Next".phrase }
  public var back: Phrase { "Back".phrase }
  public var close: Phrase { "Close".phrase }
  public var cancel: Phrase { "Cancel".phrase }
  public var done: Phrase { "Done".phrase }
  public var save: Phrase { "Save".phrase }
  public var ok: Phrase { "OK".phrase }
  public var yes: Phrase { "Yes".phrase }
  public var no: Phrase { "No".phrase }
  public var noThanks: Phrase { "No thanks".phrase }
  public var notNow: Phrase { "Not now".phrase }
  public var notTonight: Phrase { "Not tonight".phrase }
  public var noneOfThese: Phrase { "None of these".phrase }
  public var lockNow: Phrase { "Lock now".phrase }
  public var lockAppsNow: Phrase { "Lock apps now".phrase }
  public var unlockMyApps: Phrase { "Unlock my apps".phrase }
  public var keepItLocked: Phrase { "Keep it locked".phrase }
  public var keepThemLocked: Phrase { "Keep them locked".phrase }
  public var itsUrgent: Phrase { "It’s urgent".phrase }
  public var skipTonight: Phrase { "Skip tonight".phrase }
  public var useTheseTimes: Phrase { "Use these times".phrase }
  public var changeTheTimes: Phrase { "Change the times".phrase }
  public var chooseApps: Phrase { "Choose apps".phrase }
  public var seeYourPlan: Phrase { "See your plan".phrase }
  public var writeTomorrowsTasks: Phrase { "Write tomorrow’s tasks".phrase }
  public var canSleepQuestion: Phrase { "Can’t sleep?".phrase }
  public var iCantSleep: Phrase { "I can’t sleep".phrase }
  public var callOrTextForHelp: Phrase { "Call or text for help".phrase }
  public var seeWhatCanHelp: Phrase { "See what can help".phrase }
  public var continueSetup: Phrase { "Continue setup".phrase }
  public var allow: Phrase { "Allow".phrase }
  public var dontAllow: Phrase { "Don’t allow".phrase }

  // The plan's lines and the headings around them.
  public var freeTime: Phrase { "Free time".phrase }
  public var dimTheLights: Phrase { "Dim the lights".phrase }
  public var lastCoffee: Phrase { "Last coffee".phrase }
  public var goOutside: Phrase { "Go outside".phrase }
  public var imOutside: Phrase { "I’m outside".phrase }
  public var reminder: Phrase { "Last reminder".phrase }
  public var wakeUp: Phrase { "Wake up".phrase }
  public var fallAsleep: Phrase { "Fall asleep".phrase }
  public var tomorrowsTasks: Phrase { "Tomorrow’s tasks".phrase }
  public var comingUp: Phrase { "Coming up".phrase }
  public var yourPlan: Phrase { "Your plan".phrase }
  public var yourSleep: Phrase { "Your sleep".phrase }
  public var yourWindow: Phrase { "Your window".phrase }
  /// Said where someone changes what their friends see of them: it's held until the one moment a day everybody's goes.
  public var goesWithinADay: Phrase { "Yours will go up on theirs within a day.".phrase }
  public var howSleepWorks: Phrase { "How sleep works".phrase }
  public var asEarlyAsItGoes: Phrase { atALimit("Earliest", "That’s as early as it goes.") }
  public var asLateAsItGoes: Phrase { atALimit("Latest", "That’s as late as it goes.") }
  /// One word has room beside the name of a time in the narrowest box, so nothing moves as it comes.
  private func atALimit(_ word: String, _ whole: String) -> Phrase {
    Phrase(word, spoken: whole, large: whole)
  }
  /// Why a time can't be moved further, beside its name.
  public func limit(canLess: Bool, canMore: Bool) -> Phrase? {
    canLess ? (canMore ? nil : asLateAsItGoes) : asEarlyAsItGoes
  }
  public var helpWithSleep: Phrase { "Help with sleep".phrase }
  public var sleepInDayQuestion: Phrase { "Do you usually sleep in the day?".phrase }
  public var planCantBeRead: Phrase { "Your plan can’t be read right now.".phrase }
  public func appsStillLock(at time: TimeOfDay) -> Phrase {
    "Your apps still lock at \(Format.time(time)).".phrase
  }
  public var tryAgain: Phrase { "Try again".phrase }
  public var cantSeeSleep: Phrase { "\(name) can’t see when you sleep.".phrase }
  public var needsWatch: Phrase {
    "That needs a watch or ring that saves to Apple Health. Your plan works without\u{a0}it.".phrase
  }
  public var appsLockAt: Phrase { "Apps lock at".phrase }
  public var appsLockedUntil: Phrase { "Apps locked until".phrase }
  public var callsStillWork: Phrase { "Phone calls and your other apps still work.".phrase }
  public var youToldTheApp: Phrase { "You told \(name)".phrase }
  public var pauseTheApp: Phrase { "Pause \(name)".phrase }
  public var setupIsntFinished: Phrase { "Setup isn’t finished".phrase }
  public var hitASnag: Phrase { "\(name) hit a snag".phrase }

  // The windows' names.
  public var rooftops: Phrase { "Rooftops".phrase }
  public var openSea: Phrase { "Open sea".phrase }
  public var plainSky: Phrase { "Plain sky".phrase }
  public var mountainLake: Phrase { "Mountain lake".phrase }
  public var rain: Phrase { "Rain".phrase }
  public var nightTrain: Phrase { "Night train".phrase }
  public var firstSnow: Phrase { "First snow".phrase }
  public var nightFlight: Phrase { "Night flight".phrase }
  public var orbit: Phrase { "Orbit".phrase }

  /// Nil for a window this version doesn't know.
  public func windowName(_ id: WindowID) -> Phrase? {
    switch id.rawValue {
    case "roofs": rooftops
    case "sea": openSea
    case "plain": plainSky
    case "lake": mountainLake
    case "rain": rain
    case "train": nightTrain
    case "snow": firstSnow
    case "wing": nightFlight
    case "orbit": orbit
    default: nil
    }
  }

  public func appsLock(_ apps: Int) -> Phrase {
    "\(Format.apps(apps)) \(apps == 1 ? "locks" : "lock")".phrase
  }

  public func appsLockedUntil(_ time: TimeOfDay) -> Phrase {
    "Apps locked until \(Format.time(time))".phrase
  }

  public func freeTimeUntil(_ time: TimeOfDay) -> Phrase {
    "Free time until \(Format.time(time))".phrase
  }

  public func wellSpent(_ evenings: Int, of all: Int) -> Phrase {
    "\(evenings) of \(all) well spent".phrase
  }

  public func keep(_ time: TimeOfDay) -> Phrase { "Keep \(Format.time(time))".phrase }

  public var lines: [Line] {
    let labels = [
      tonight, sleep, friends, settings, freeTime, dimTheLights, lastCoffee, goOutside, reminder,
      wakeUp, fallAsleep, tomorrowsTasks, comingUp, yourPlan, yourSleep, yourWindow, goesWithinADay,
      howSleepWorks, asEarlyAsItGoes, asLateAsItGoes,
      helpWithSleep, appsLockAt, appsLockedUntil, youToldTheApp, hitASnag, setupIsntFinished,
      rooftops, openSea,
      plainSky, mountainLake, rain, nightTrain, firstSnow, nightFlight, orbit,
    ]
    let buttons = [
      getStarted, continueOn, next, back, close, cancel, done, save, ok, yes, no, noThanks, notNow,
      notTonight, noneOfThese, lockNow, lockAppsNow, unlockMyApps, keepItLocked, keepThemLocked,
      tryAgain,
      itsUrgent, skipTonight, useTheseTimes, changeTheTimes, chooseApps, seeYourPlan,
      writeTomorrowsTasks, canSleepQuestion, iCantSleep, callOrTextForHelp, seeWhatCanHelp,
      continueSetup, allow,
      dontAllow, pauseTheApp, imOutside, keep(TimeOfDay(23, 10)),
    ]
    let late = TimeOfDay(22, 30)
    let text = [
      sleepInDayQuestion, planCantBeRead, appsStillLock(at: late), callsStillWork, appsLock(1),
      appsLock(50), appsLockedUntil(late),
      freeTimeUntil(late), cantSeeSleep, needsWatch, wellSpent(18, of: 21), goesWithinADay,
    ]
    return labels.map { Line($0, .label) } + buttons.map { Line($0, .button) }
      + text.map { Line($0, .text) }
  }
}

extension String {
  fileprivate var phrase: Phrase { Phrase(self) }
}
