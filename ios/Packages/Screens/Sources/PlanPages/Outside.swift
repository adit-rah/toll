import Foundation
import Promises
import SafetyCheck

/// Waking, and going outside after it. Tonight and the line's own page both go by this.
extension Snapshot {
  package func hour(of date: Date) -> Int { calendar.component(.hour, from: date) }

  package func hours(of night: Night) -> UsualHours.Hours? {
    usual?.byWeekday[night.weekday(in: calendar)]
  }

  package func usualUnlock(of night: Night) -> Date? {
    hours(of: night).flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)?.unlock
    }
  }

  /// The last wake-up that has happened, whatever hour they sleep.
  package var lastWake: Date? {
    [
      morning(.alarm)?.at, usualUnlock(of: night.adding(-1, in: calendar)), usualUnlock(of: night),
    ].compactMap { $0 }.filter { $0 <= now }.max()
  }

  package var slept: Int? { facts.value(.lastNightMinutes, at: now) }
  package var isShortNight: Bool { slept.map { $0 < Numbers.shortNightMinutes } ?? false }

  /// The widget's own safety check, so no page says what the widget may not.
  package func approved(_ topics: Set<Message.Topic>, _ title: Phrase) -> Message? {
    var situation = situation
    if isShortNight { situation.insert(.veryShortNight) }
    let message = Message(
      id: "home", rank: .morning, title: title, shows: DateInterval(start: now, duration: 60),
      topics: topics)
    return SafetyCheck().check(message, for: situation, at: now)?.message
  }

  /// This morning's time to go, from waking until a little after it. Nil once they've been.
  package var goingOutside: (at: Date, ends: Date, hasTime: Bool)? {
    guard facts.value(.beenOutside, at: now) != true, let line = outsideLine, now < line.ends
    else { return nil }
    return line
  }

  /// They've been out, for as long as going out would have been asked of them.
  package var hasBeenOutside: Bool {
    guard facts.value(.beenOutside, at: now) == true, let line = outsideLine, let wake = lastWake
    else { return false }
    return wake <= now && now < line.ends
  }

  /// Someone who can't get out has nothing to say they're outside with, and nor has anyone who isn't
  /// up.
  package var asksIfOutside: Bool {
    guard let goingOutside, !opensCurtains, let wake = lastWake else { return false }
    return wake <= now && goingOutside.at.timeIntervalSince(wake) < Numbers.sameMorningSeconds
  }

  package var opensCurtains: Bool { facts.value(.opensCurtains, at: now) == true }

  /// While it may still be dark there's no time to give, and the plan counts from waking.
  private var outsideLine: (at: Date, ends: Date, hasTime: Bool)? {
    guard approved([.reminder], Phrase("Go outside")) != nil, let moment = morning(.goOutside)
    else { return nil }
    func line(_ at: Date, isDark: Bool) -> (at: Date, ends: Date, hasTime: Bool) {
      (at, at.addingTimeInterval(Double(Numbers.goOutsideUntilMinutes) * 60), !isDark)
    }
    if moment.line.time == nil, case .afterWaking(let minutes) = moment.line.reason {
      return lastWake.map { line($0.addingTimeInterval(Double(minutes) * 60), isDark: true) }
    }
    let wake = morning(.alarm)?.at ?? morning(.unlock)?.at
    let isDark = wake.map { hour(of: $0) < TimeOfDay.lightFromHour } ?? false
    return line(moment.at, isDark: isDark && !opensCurtains)
  }
}

/// The messages' name for it, so the pages and the widget go by the same fact.
extension FactKey where Value == Bool {
  package static var beenOutside: Self { .init("outside.today") }
}
