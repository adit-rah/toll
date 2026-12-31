import Foundation
import PlanEngine
import Promises
import Words

/// What the plan's pages say. Pictures' words are letter for letter.
public struct PlanPageWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // MARK: The plan

  var noPlanYet: Phrase { "Your plan isn’t set up yet.".phrase }
  var notInYourPlan: Phrase { "Not in your plan".phrase }
  var add: Phrase { "Add".phrase }
  var addIt: Phrase { "Add it to my plan".phrase }
  var somethingIsntWorking: Phrase { "Something isn’t working".phrase }
  var alarm: Phrase { "Alarm".phrase }
  var alarmOn: Phrase { "Alarm on".phrase }
  func setYourOwnAlarm(_ at: String) -> Phrase { "Set your own alarm for \(at)".phrase }
  /// The same as a sentence by itself, where there's no alarm for the app to add.
  func setYourOwnAlarmInstead(_ at: String?) -> Phrase {
    at.map { "Set your own alarm for \($0).".phrase } ?? "Set your own alarm.".phrase
  }
  func onWeekends(_ at: String) -> Phrase { "\(at) on weekends".phrase }
  var openTheCurtains: Phrase { "Open the curtains".phrase }
  var onYourHomeScreen: Phrase { "Shown on Tonight".phrase }
  var onceItsLight: Phrase { "Once it’s light".phrase }
  var goOutsideOnceLight: Phrase { "Go outside once it’s light".phrase }
  func until(_ at: String) -> Phrase { "Until \(at)".phrase }
  var appsLock: Phrase { "Apps lock".phrase }
  func lockName(_ apps: Int) -> Phrase { apps > 0 ? shared.appsLock(apps) : appsLock }
  var nightLock: Phrase { "Night lock".phrase }
  func keep(_ at: String) -> Phrase { "Keep \(at)".phrase }
  var appsUnlock: Phrase { "Apps unlock".phrase }
  /// Only a lock that will come is said to be done for them.
  func lockDetail(_ lock: LockStatus) -> Phrase {
    switch lock.outlook {
    case .locks, .due, .locked, .unlocked: "\(name) does this for you".phrase
    case .overdue: "Apps should be open by now".phrase
    case .wontLock(.paused): "Paused".phrase
    case .wontLock(.away): "Off while you’re away".phrase
    case .wontLock(.skipped): "Not tonight".phrase
    case .wontLock(.accessOff), .wontLock(.appsGone), .wontLock(.timersRefused):
      "Locking is off".phrase
    case .wontLock(.noApps): "You haven’t chosen any apps.".phrase
    case .wontLock(.noTimes): "No lock times yet".phrase
    case .wontLock(.cantTell): "\(name) can’t check the lock right now".phrase
    }
  }
  var bedWhenSleepy: Phrase { "Bed when you’re sleepy".phrase }
  var often: Phrase { "Often around this time".phrase }
  var undo: Phrase { "Undo".phrase }

  func next(_ kind: PlanLineKind, _ at: String, curtains: Bool = false) -> Phrase {
    let what =
      switch kind {
      case .alarm: "alarm at"
      case .goOutside: curtains ? "open the curtains by" : "go outside by"
      case .lastCoffee: "last coffee by"
      case .freeTime: "free time at"
      case .dimLights: "dim the lights at"
      case .tomorrowsTasks: "write tomorrow’s tasks at"
      case .reminder: "reminder at"
      case .lock: "apps lock at"
      case .unlock: "wake up at"
      }
    return "Next: \(what) \(at)".phrase
  }

  func why(_ out: LeftOut.Why) -> Phrase {
    switch out {
    case .theyRemovedIt: "You took it out".phrase
    case .notAsked: "Your answers haven’t asked for it".phrase
    case .answerRuledItOut: "Left out because of your answers".phrase
    case .situation: "Left out for now".phrase
    case .shortOfSleep: "Left out while your nights are short".phrase
    case .justTheLock: "Just the lock, for now".phrase
    }
  }

  // MARK: A line's page

  func why(_ at: String) -> Phrase { "Why \(at)?".phrase }
  /// The plan's own words for why a line has its time.
  func reason(_ line: PlanLine) -> Phrase { PlanWords.reason(line) }
  var whatWasUsed: Phrase { "What \(name) used".phrase }
  var whenYouFallAsleep: Phrase { "When you usually fall asleep".phrase }
  var whenYouWake: Phrase { "When you usually wake up".phrase }
  func source(_ from: TimesFrom) -> Phrase {
    switch from {
    case .sleep(let nights): "From \(Format.nights(nights)) in Apple Health".phrase
    case .steps: "From when your steps stop and start".phrase
    case .typed: shared.youToldTheApp
    }
  }
  var mostDays: Phrase { "Most days".phrase }
  var coffeeAfterLunch: Phrase { "Coffee after lunch".phrase }
  var fair: Phrase { "Fair".phrase }
  var generalRule: Phrase { "A general rule, not from your nights.".phrase }
  func fridayAndSaturday(_ at: String) -> Phrase { "Friday and Saturday: \(at)".phrase }
  var whereFrom: Phrase { "Where this comes from".phrase }
  var change: Phrase { "Change this time".phrase }
  var takeOut: Phrase { "Take it out of my plan".phrase }
  var chooseBeforeTheLock: Phrase { "Choose a time before the lock.".phrase }

  /// The sentences about health, each in this one place.
  func health(_ kind: PlanLineKind) -> Phrase? {
    switch kind {
    case .lastCoffee:
      "In 24 studies, coffee kept cutting into sleep for about 9\u{a0}hours on average. How much you drink matters too."
        .phrase
    case .goOutside: "Daylight tells your body it’s morning.".phrase
    case .dimLights: "Low light tells your body it’s night.".phrase
    case .unlock: "Your morning helps set your night.".phrase
    case .alarm, .freeTime, .tomorrowsTasks, .reminder, .lock: nil
    }
  }

  // MARK: So far

  var soFar: Phrase { "Your plan so far".phrase }
  func changes(_ count: Int, since month: String) -> Phrase {
    "\(count)\u{a0}\(count == 1 ? "change" : "changes") since \(month)".phrase
  }
  var whereTodayWent: Phrase { "Where today went".phrase }
  var howSure: Phrase { "How sure we are".phrase }
  var nothingChanged: Phrase { "Nothing has changed yet.".phrase }
  var hereInTheDay: Phrase { "This list is here in the day.".phrase }
  var firstNight: Phrase { "First night".phrase }
  func lockAt(_ at: String) -> Phrase { "Lock at \(at)".phrase }
  func on(_ day: String, _ said: Phrase) -> Phrase { "\(day). \(said.text)".phrase }
  var youSaidYes: Phrase { "You said yes".phrase }
  var youSaidKeep: Phrase { "You said keep it".phrase }
  var youChose: Phrase { "You chose it".phrase }
  var youAddedIt: Phrase { "You added it".phrase }
  var youTookItOut: Phrase { "You took it out".phrase }
  var started: Phrase { "Started".phrase }
  var ended: Phrase { "Ended".phrase }
  var keptYourTimes: Phrase { "Kept your times".phrase }
  func kept(_ at: String) -> Phrase { "Kept \(at)".phrase }
  var afewCups: Phrase { "You have a few cups after lunch".phrase }
  var fromYourAnswer: Phrase { "From your answer".phrase }
  func sleepLater(_ days: String) -> Phrase { "You sleep later on \(days)".phrase }

  /// Nil where the event's own words say it.
  func why(_ why: PlanEvent.Why?) -> Phrase? {
    if case .answered = why { fromYourAnswer } else { nil }
  }

  func said(_ why: PlanEvent.Why?, about change: PlanChange, in calendar: Calendar) -> Phrase? {
    switch why {
    case .theyChose: youChose
    case .sleepsLater:
      if case .oneWeekday(let day, _) = change {
        sleepLater(Self.weekdays[(day + 6) % 7])
      } else {
        sleepLater("Fridays and Saturdays")
      }
    case .saidKeep: youSaidKeep
    case .saidYes, .answered, nil: nil
    }
  }
  func added(_ line: Phrase) -> Phrase { "Added: \(line.text)".phrase }
  func takenOut(_ line: Phrase) -> Phrase { "Taken out: \(line.text)".phrase }

  func byHand(_ kind: PlanLineKind, _ at: String, _ line: Phrase) -> Phrase {
    switch kind {
    case .lock: lockAt(at)
    case .unlock: "Wake up at \(at)".phrase
    case .lastCoffee: "Last coffee by \(at)".phrase
    default: "\(line.text) at \(at)".phrase
    }
  }

  private static let weekdays = [
    "Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays",
  ]

  /// Nil for a change to one night, which the plan itself doesn't keep.
  func changed(_ change: PlanChange, in calendar: Calendar) -> Phrase? {
    switch change {
    case .earlyStart, .lateEvent, .clocksChange: nil
    case .earlier(let lock), .lockSooner(let lock), .lockLater(let lock), .goBack(let lock):
      lockAt(Format.time(lock))
    case .oneWeekday(let day, let lock):
      "\(Self.weekdays[(day + 6) % 7]) lock at \(Format.time(lock))".phrase
    case .weekends(let lock, _):
      "Friday and Saturday lock at \(Format.time(lock))".phrase
    case .steadyMornings(let wake, let weekend):
      "Wake at \(Format.time(wake)), weekends \(Format.time(weekend))".phrase
    }
  }

  /// Nil for what the list leaves unsaid: a health answer isn't written where someone may look on.
  func situation(_ situation: Situation) -> Phrase? {
    let names: [(Situation, String)] = [
      (.justTheLock, "Just the lock"), (.newBaby, "New baby"), (.hardTime, "A hard time"),
      (.ill, "Ill"), (.away, "Away"), (.shifts, "Shifts"), (.somethingBig, "Something big"),
      (.ramadan, "Ramadan"),
    ]
    return names.first { situation == $0.0 }.map { $0.1.phrase }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
