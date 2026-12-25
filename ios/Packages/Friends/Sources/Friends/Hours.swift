import Foundation
import Promises

/// Every question about a clock, in one place. A friend's window is worked out from theirs, and nothing
/// that came from their phone but a goodnight can change it before the next noon.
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
    let there = there(seen.timeZone, calendar)
    let clock = hour(now, there)
    let part: FriendWindow.Hour =
      switch clock {
      case Numbers.nightHours: .night
      case Numbers.morningHours: .morning
      case Numbers.dayHours: .day
      default: .evening
      }
    // Only in the evening: the light is on by day whatever anyone said, so it never says someone's up.
    var isOut = false
    if part == .evening {
      isOut = goodnight == Night(containing: now, in: there)
      if let out = seen.goesOutAt, out.hour >= Numbers.dayHours.upperBound {
        isOut = isOut || clock * 60 + there.component(.minute, from: now) >= out.minutes
      }
    }
    return FriendWindow(look: seen.look, hour: part, lightIsOn: !isOut)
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

  static func nextMidnight(_ now: Date, _ calendar: Calendar) -> Date {
    calendar.dateInterval(of: .day, for: now)?.end ?? now
  }

  static func noonAfter(_ now: Date, _ calendar: Calendar) -> Date {
    let next = Night(containing: now, in: calendar).adding(1, in: calendar)
    return next.date(at: TimeOfDay(12), in: calendar) ?? now
  }
}
