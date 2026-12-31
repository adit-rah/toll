import Foundation
import Promises
import SafetyCheck

/// The hours after waking: what was slept, whether it's safe to drive, and going outside.
extension Snapshot {
  static var drivingWarning: Phrase { SafetyCheck.drivingWarning }

  /// The widget's own safety check, so home never says what the widget may not.
  func approved(_ topics: Set<Message.Topic>, _ title: Phrase) -> Message? {
    var situation = situation
    if isShortNight { situation.insert(.veryShortNight) }
    let message = Message(
      id: "home", rank: .morning, title: title, shows: DateInterval(start: now, duration: 60),
      topics: topics)
    return SafetyCheck().check(message, for: situation, at: now)?.message
  }

  var slept: Int? { facts.value(.lastNightMinutes, at: now) }
  private var isShortNight: Bool { slept.map { $0 < Numbers.shortNightMinutes } ?? false }

  func usualUnlock(of night: Night) -> Date? {
    hours(of: night).flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)?.unlock
    }
  }

  /// The last wake-up that has happened, whatever hour they sleep.
  private var lastWake: Date? {
    [
      morning(.alarm)?.at, usualUnlock(of: night.adding(-1, in: calendar)), usualUnlock(of: night),
    ].compactMap { $0 }.filter { $0 <= now }.max()
  }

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
    guard facts.value(.beenOutside, at: now) != true, mayRemind, let line = outsideLine else {
      return nil
    }
    let ends = line.at.addingTimeInterval(Double(Numbers.goOutsideUntilMinutes) * 60)
    guard now < ends else { return nil }
    return Coming(what: .line(.goOutside), at: line.at, ends: ends, hasTime: !line.isDark)
  }

  /// They've been out, for as long as going out would have been asked of them.
  var hasBeenOutside: Bool {
    guard facts.value(.beenOutside, at: now) == true, mayRemind, let line = outsideLine,
      let wake = lastWake
    else { return false }
    let grace = Double(Numbers.goOutsideUntilMinutes) * 60
    return wake <= now && now < line.at.addingTimeInterval(grace)
  }

  /// Someone who can't get out has nothing to say they're outside with, and nor has anyone who isn't
  /// up.
  var asksIfOutside: Bool {
    guard let outside, !opensCurtains, let wake = lastWake else { return false }
    return wake <= now && outside.at.timeIntervalSince(wake) < Numbers.soonSeconds
  }

  var opensCurtains: Bool { facts.value(.opensCurtains, at: now) == true }

  private var mayRemind: Bool { approved([.reminder], "Go outside".phrase) != nil }

  /// While it may still be dark there's no time to give, and the plan counts from waking.
  private var outsideLine: (at: Date, isDark: Bool)? {
    guard let moment = morning(.goOutside) else { return nil }
    if moment.line.time == nil, case .afterWaking(let minutes) = moment.line.reason {
      guard let wake = lastWake else { return nil }
      return (wake.addingTimeInterval(Double(minutes) * 60), true)
    }
    let wake = morning(.alarm)?.at ?? morning(.unlock)?.at
    let isDark = wake.map { hour(of: $0) < TimeOfDay.lightFromHour } ?? false
    return (moment.at, isDark && !opensCurtains)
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
