import CantSleepPages
import Promises
import StartKeepers

@testable import HealthPages
@testable import SetupPages

extension Made {
  static let nightChoices = NightChoices.Kept(
    callFirst: SomeoneToCall(name: "Robin Example", number: "555-0142"), topic: .house)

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
    kept.choosesApps = true
    kept.halfway = kept.answers
    return kept
  }

  static var health: HealthKept {
    var kept = HealthKept()
    kept.askedSigns = true
    return kept
  }
}
