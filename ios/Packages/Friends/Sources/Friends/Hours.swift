import Foundation
import Promises

/// Every question about a clock, in one place, but for how a friend's window looks, which the
/// widget asks too.
enum Hours {
  static func hour(_ now: Date, _ calendar: Calendar) -> Int {
    calendar.component(.hour, from: now)
  }

  static func mayWrite(_ now: Date, _ calendar: Calendar) -> Bool {
    !Numbers.quietHours.contains(hour(now, calendar))
  }

  /// The clock where they are, or this phone's when they don't share theirs.
  static func there(_ zone: String?, _ calendar: Calendar) -> Calendar {
    var there = calendar
    if let zone = zone.flatMap(TimeZone.init(identifier:)) { there.timeZone = zone }
    return there
  }

  static func window(of seen: Seen, goodnight: Night?, at now: Date, _ calendar: Calendar)
    -> FriendWindow
  {
    .seen(
      look: seen.look, timeZone: seen.timeZone, goesOutAt: seen.goesOutAt,
      saidGoodnight: goodnight, at: now, calendar: calendar)
  }

  /// The night a note is about. "Good morning" is about the one that's over, and what's said in the
  /// morning about tomorrow is about the one to come.
  static func night(of note: Note, at now: Date, _ calendar: Calendar) -> Night {
    let night = Night(containing: now, in: calendar)
    let isMorning = hour(now, calendar) < 12
    return switch note {
    case .goodMorning: isMorning ? night : night.adding(-1, in: calendar)
    case .bigDay, .talkTomorrow: isMorning ? night.adding(1, in: calendar) : night
    case .goodnight, .goToBed, .sleepIn: night
    }
  }

  /// Until noon the next day, and "Good morning" until that day is over: it mustn't be there the
  /// morning after. By the clock of whoever wrote it, since the night in it is theirs.
  static func shows(
    _ note: Note, about night: Night, from zone: String?, at now: Date, _ mine: Calendar
  )
    -> Bool
  {
    let there = there(zone, mine)
    let tonight = Night(containing: now, in: there)
    // A day of room for a clock that's off, and for one that isn't shared.
    guard night <= tonight.adding(1, in: there) else { return false }
    guard note == .goodMorning else { return night >= tonight }
    return night >= tonight || (night.adding(1, in: there) == tonight && hour(now, there) >= 12)
  }

  /// "Go to bed" is for this evening, and for someone who's still up after midnight.
  static func showsGoToBed(taken night: Night, at now: Date, _ calendar: Calendar) -> Bool {
    let hour = hour(now, calendar)
    return night == Night(containing: now, in: calendar)
      && (hour >= 12 || Numbers.quietHours.contains(hour))
  }

  /// The moment from which `shows` says no.
  static func ends(_ note: Note, about night: Night, from zone: String?, _ mine: Calendar) -> Date?
  {
    let there = there(zone, mine)
    let hour = TimeOfDay(note == .goodMorning ? 0 : 12)
    return night.adding(1, in: there).date(at: hour, in: there)
  }

  /// The moment from which `showsGoToBed` says no.
  static func goToBedEnds(taken night: Night, _ calendar: Calendar) -> Date? {
    night.date(at: TimeOfDay(Numbers.quietHours.upperBound), in: calendar)
  }

  /// Tonight, or in the morning the night to come.
  static func toCome(_ now: Date, _ calendar: Calendar) -> Night {
    let night = Night(containing: now, in: calendar)
    return hour(now, calendar) < 12 && mayWrite(now, calendar)
      ? night.adding(1, in: calendar) : night
  }

  /// Whether a night by a friend's clock is this phone's night, and not the one before: a note may be
  /// fetched a day late. Their night began at their noon, hours from this one's, so the nearest
  /// counts.
  static func isThisEvening(
    _ night: Night, from zone: String?, at now: Date, _ mine: Calendar
  ) -> Bool {
    let noon = TimeOfDay(12)
    let tonight = Night(containing: now, in: mine)
    guard let theirs = night.date(at: noon, in: there(zone, mine)),
      let ours = tonight.date(at: noon, in: mine)
    else { return false }
    return theirs.timeIntervalSince(ours) > -12 * 3600
  }

  static func nextMidnight(_ now: Date, _ calendar: Calendar) -> Date {
    calendar.dateInterval(of: .day, for: now)?.end ?? now
  }

  static func noonAfter(_ now: Date, _ calendar: Calendar) -> Date {
    let next = Night(containing: now, in: calendar).adding(1, in: calendar)
    return next.date(at: TimeOfDay(12), in: calendar) ?? now
  }
}
