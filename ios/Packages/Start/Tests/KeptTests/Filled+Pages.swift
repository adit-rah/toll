import CantSleepPages
import Promises
import SettingsPages
import StartKeepers

@testable import HealthPages
@testable import SetupPages

extension Made {
  static let nightChoices = NightChoices.Kept(
    callFirst: SomeoneToCall(name: "Robin Example", number: "555-0142"), topic: .house)

  static var choices: SettingsKept {
    var kept = SettingsKept()
    kept.home = homeOrder
    kept.back = next
    kept.told = ["lieAwake": ["yes"]]
    kept.said = [
      "leaves.weekday": .init(value: .time(morning), at: date),
      "naps": .init(value: .yes(true), at: later), "big.day": .init(value: .day(night), at: date),
    ]
    kept.forgotten = ["outside.today": later]
    kept.sky = SkyPlace(
      city: "Example", latitude: 60, longitude: 5, timeZone: "Europe/Oslo", snowyWinters: true,
      corrected: true)
    return kept
  }

  static var setup: SetupKept {
    var kept = SetupKept()
    kept.page = .whichApps
    kept.keepsUp = [.cantStopThinking]
    kept.answered = true
    kept.week = SleepTimes(asleep: time, awake: morning)
    kept.weekend = SleepTimes(asleep: TimeOfDay(23, 5), awake: TimeOfDay(8))
    kept.sentWeekend = true
    kept.bed = time
    kept.locks = usual
    kept.sentLocks = true
    kept.justTheLock = true
    kept.sleepsInDay = true
    kept.sawApps = true
    kept.finished = true
    kept.owesThePlan = true
    return kept
  }

  static var health: HealthKept {
    var kept = HealthKept()
    kept.askedSigns = true
    return kept
  }
}
