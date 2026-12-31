import Foundation
import PlanPages
import Promises
import SafetyCheck

/// The hours after waking: what was slept, whether it's safe to drive, and going outside.
extension Snapshot {
  static var drivingWarning: Phrase { SafetyCheck.drivingWarning }

  private var isAfterWaking: Bool {
    let fallback = onDate(of: now, hour: Numbers.warningWithoutTimesHour)
    guard let wake = lastWake ?? fallback else { return false }
    let noon = onDate(of: wake, hour: 12) ?? wake
    let few = wake.addingTimeInterval(Numbers.warningHours * 3600)
    return wake <= now && now < max(noon, few)
  }

  var needsDrivingWarning: Bool {
    (isShortNight || facts.value(.fallsAsleepInDay, at: now) == true) && isAfterWaking
  }

  /// Whether the big number is last night's sleep. A short night's stays as long as its warning does.
  var saysSlept: Bool {
    guard shows(.lastNight), slept != nil, let wake = lastWake, wake <= now else { return false }
    let until = onDate(of: now, hour: TimeOfDay.morningUntilHour)
    guard isShortNight ? isAfterWaking : until.map({ now < $0 }) == true else { return false }
    let message = approved([.sleepLength], "You slept".phrase)
    return message != nil && (!isShortNight || message?.detail != nil)
  }

  // MARK: Going outside

  /// This morning's line, from waking until a little after its time.
  var outside: Coming? {
    goingOutside.map {
      Coming(what: .line(.goOutside), at: $0.at, ends: $0.ends, hasTime: $0.hasTime)
    }
  }

  // MARK: Today's tasks

  /// What was written for today, from when its night is over.
  var tasksForToday: [TomorrowsTask] {
    tasks.filter { task in
      let written = task.night
      let noon = written.adding(1, in: calendar).date(at: TimeOfDay(12), in: calendar)
      guard noon.map({ calendar.isDate($0, inSameDayAs: now) }) == true else { return false }
      let over = usualUnlock(of: written) ?? onDate(of: now, hour: Numbers.tasksFromHour)
      return over.map { $0 <= now } == true
    }
  }

  // MARK: What Tonight shows

  func shows(_ part: HomeOrder.Part) -> Bool {
    !(own[.homeOrder] ?? HomeOrder()).hidden.contains(part)
  }
}
