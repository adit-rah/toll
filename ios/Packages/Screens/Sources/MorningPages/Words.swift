import Alarm
import Foundation
import Promises
import Words

struct MorningWords: WordBook {
  let name: AppName
  let shared: SharedWords

  init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }

  // Your mornings.
  /// To the hour, and a half goes down: 2 h 30 min is "about 2 hours".
  func later(_ minutes: Int) -> Phrase {
    Phrase("You wake up about \(Format.hours(max(1, (minutes + 29) / 60))) later on weekends.")
  }
  let weekdays = Phrase("Weekdays")
  let weekends = Phrase("Weekends")
  let thatsCommon = Phrase(
    "That’s common. If you’re short of sleep in the week, sleeping in can help.")
  let chooseWakeUp = Phrase("Choose a wake-up time")
  let keepIt = Phrase("Keep it like this")
  func spokenChart(_ weekday: TimeOfDay, _ weekend: TimeOfDay) -> Phrase {
    Phrase(
      "Weekdays, around \(Format.time(weekday)). Weekends, around \(Format.time(weekend)).")
  }

  // Which time.
  let whenToWake = Phrase("When would you like to wake up?")
  func everyDay(_ time: TimeOfDay) -> Phrase { Phrase("\(Format.time(time)) every day") }
  let sameEveryDay = Phrase("The same every day")
  func laterOnWeekends(_ time: TimeOfDay, _ weekend: TimeOfDay) -> Phrase {
    Phrase("\(Format.time(time)), or \(Format.time(weekend)) on weekends")
  }
  let anExtraHour = Phrase("An extra hour")
  let anotherTime = Phrase("Another time")
  let noAlarm = Phrase("No alarm")

  // Friday evening.
  let whatTimeTomorrow = Phrase("What time tomorrow?")
  let itsSaturday = Phrase("Tomorrow is Saturday, so your alarm can wait.")
  let usualWeekend = Phrase("Your usual weekend time")
  let sameAsToday = Phrase("Same as today")

  // Whether it will ring.
  let alarmOn = Phrase("Alarm on")
  func setYourOwn(_ time: TimeOfDay) -> Phrase { AlarmWords(name: name).setYourOwn(time) }
  let setYourOwn = Phrase("Set your own alarm.")
  func reason(_ why: AlarmsHeld.Trouble) -> Phrase {
    switch why {
    case .notAsked: Phrase("\(name) can’t set alarms until you allow it.")
    case .notAllowed: Phrase("Alarms are turned off for \(name) in Settings.")
    case .notSet: Phrase("iPhone didn’t set this one.")
    }
  }
  var openThere: Phrase {
    Phrase("If you change time zones before then, open \(name) when you arrive.")
  }
  let openSettings = Phrase("Open Settings")

  var lines: [Line] {
    let times = [TimeOfDay(7), .init(0), .init(12), .init(10, 45)]
    let titles =
      [whenToWake, whatTimeTomorrow, alarmOn, noAlarm, setYourOwn] + times.map(setYourOwn)
      + [61, 120, 150].map(later)
    let texts =
      [thatsCommon, itsSaturday, openThere] + AlarmsHeld.Trouble.allCases.map(reason)
      + times.flatMap { [everyDay($0), laterOnWeekends($0, $0), spokenChart($0, $0)] }
    let labels = [
      weekdays, weekends, sameEveryDay, anExtraHour, anotherTime, usualWeekend, sameAsToday,
    ]
    let buttons = [chooseWakeUp, keepIt, openSettings]
    return titles.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + labels.map { Line($0, .label) } + buttons.map { Line($0, .button) }
  }
}

extension String {
  var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
