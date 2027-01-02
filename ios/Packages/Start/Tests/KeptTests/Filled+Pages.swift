import Alarm
import CantSleepPages
import Foundation
import Promises
import QuestionPages
import SettingsPages
import StartKeepers
import SundayPages

@testable import BadNightPages
@testable import HealthPages
@testable import SetupPages
@testable import SleepRecord
@testable import TheDay
@testable import Trials

extension Made {
  static var sunday: SundayKept {
    SundayKept(justTheLockAsked: true, keptPlan: Night(year: 2026, month: 12, day: 20))
  }

  static var zones: ZoneLog {
    var zones = ZoneLog()
    zones.saw("America/Toronto", at: Date(timeIntervalSince1970: 1_797_800_000))
    return zones
  }

  static var leaving: LeavingKept {
    var kept = LeavingKept()
    kept.weekday = TimeOfDay(8, 15)
    kept.weekend = TimeOfDay(10, 0)
    kept.differsEveryDay = true
    return kept
  }

  static let alarm = AlarmChoices(
    weekend: TimeOfDay(8, 30), once: .init(night, morning, chosen: date), nap: later)

  static let roughDay = RoughDayKeeper.Kept(
    day: RoughDay(night: night, onHomeScreen: true, said: date))

  static let keptTimes = ["lastCoffee 840 1350"]

  static let nightChoices = NightChoices.Kept(
    callFirst: SomeoneToCall(name: "Robin Example", number: "555-0142"), topic: .house)

  /// Where the city below is: anywhere else, the sky isn't that city's.
  static var atHome: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Oslo") ?? .gmt
    return calendar
  }

  static var choices: SettingsKept {
    var kept = SettingsKept()
    kept.home = homeOrder
    kept.back = next
    kept.pickUpSaid = next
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
    kept.sawOffers = true
    kept.finished = true
    kept.owesThePlan = true
    kept.choosesApps = true
    kept.untold = Untold(
      night: Night(year: 2026, month: 12, day: 20), hasTrouble: true, answers: ["lieAwake": ["yes"]]
    )
    kept.holds = true
    kept.firstEvening = night
    kept.openedWidget = true
    kept.halfway = kept.answers
    return kept
  }

  static var health: HealthKept {
    var kept = HealthKept()
    kept.askedSigns = true
    return kept
  }

  /// One test with every field filled in, which no real one has: it's either ended or decided.
  static func trials() throws -> Trials {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
    var dice = Throw(at: date)
    let pair = Pair(Change(.lateCoffee, at: time), Change(.brightLights, at: time))
    var trial = Trial(pair, starts: night, using: &dice)
    trial.leaveOut(night, in: calendar)
    trial.read([SleepStart(night.adding(1, in: calendar), time)], in: calendar)
    trial.end(.somethingChanged)
    trial.keep([.lateCoffee])
    var until = UntilClear()
    until.looked = 20
    until.verdict = Verdict(.helped, days: 20, minutes: 40, low: 5, high: 75)
    until.over = night
    until.pausedSince = night
    until.quietSeen = night
    until.waited = night
    until.withdrawn = true
    trial.delete(night.adding(2, in: calendar), in: calendar)
    trial.until = until
    struct Whole: Encodable {
      let all: [Trial]
      let refused: Night
    }
    let written = try JSONEncoder().encode(Whole(all: [trial], refused: night))
    return try JSONDecoder().decode(Trials.self, from: written)
  }

  static var day: DayKept {
    var kept = DayKept()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
    kept.carryOut(.pick(.calendar("work")), at: date, in: calendar)
    kept.carryOut(.startTimer, at: date, in: calendar)
    kept.carryOut(.looked, at: date, in: calendar)
    return kept
  }
}
