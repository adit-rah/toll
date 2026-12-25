import Foundation
import Promises

/// Whether iPhone wakes someone one morning, and why not. Every page, message and widget says "alarm"
/// from these and from nothing else.
public struct AlarmMorning: Codable, Sendable, Equatable {
  /// The night before that morning.
  public let night: Night
  public let answer: Answer

  public enum Answer: Codable, Sendable, Equatable {
    /// iPhone lists it, for this moment.
    case rings(Date)
    case none(Why)
  }

  public enum Why: Codable, Sendable, Equatable {
    case neverChosen, takenOut
    /// No alarm on this morning only.
    case skipped
    /// It's wanted for this moment, and iPhone won't ring.
    case notAsked(Date)
    case notAllowed(Date)
    case refused(Date)
  }
}

/// The same every week. There's one only when every one of the next 7 mornings is so.
public enum AlarmWeek: Sendable, Equatable {
  case everyDay(TimeOfDay)
  case weekends(TimeOfDay, others: TimeOfDay)
}

extension Snapshot {
  /// The next 7 mornings, in order. Nil when nobody can tell what's wanted.
  public var alarmMornings: [AlarmMorning]? {
    WakeTimes(self).map { times in
      times.ahead.map { AlarmMorning(night: $0, answer: answer($0, times)) }
    }
  }

  private func answer(_ night: Night, _ times: WakeTimes) -> AlarmMorning.Answer {
    if let ring = times.ring(after: night) {
      return switch standing(ring) {
      case nil: .rings(ring)
      case .notAsked?: .none(.notAsked(ring))
      case .notAllowed?: .none(.notAllowed(ring))
      case .notSet?: .none(.refused(ring))
      }
    }
    // iPhone didn't take the old one away, so it rings whatever they chose.
    if let left = left(night, times) { return .rings(left) }
    if times.usual(after: night) != nil { return .none(.skipped) }
    let why = plan?.leftOut.first { $0.kind == .alarm }?.why
    return .none(why == .theyRemovedIt ? .takenOut : .neverChosen)
  }

  /// Nil when iPhone lists it.
  func standing(_ ring: Date) -> AlarmsHeld.Trouble? {
    let held = facts.value(.alarmsHeld, at: now)
    // Turned off since iPhone was last read.
    if allowed[.alarms] == false { return .notAllowed }
    if held?.rings.contains(ring) == true { return nil }
    if allowed[.alarms] == nil, held == nil { return .notAsked }
    return held?.trouble ?? .notSet
  }

  private func left(_ night: Night, _ times: WakeTimes) -> Date? {
    guard allowed[.alarms] != false else { return nil }
    return facts.value(.alarmsHeld, at: now)?.rings.first { ring in
      ring > now && ring != times.nap
        && times.date(TimeOfDay(of: ring, in: calendar), after: night) == ring
    }
  }

  public var alarmWeek: AlarmWeek? {
    guard let mornings = alarmMornings, mornings.count == Numbers.mornings else { return nil }
    var weekends: Set<TimeOfDay> = []
    var others: Set<TimeOfDay> = []
    for morning in mornings {
      guard case .rings(let ring) = morning.answer else { return nil }
      let time = TimeOfDay(of: ring, in: calendar)
      if morning.night.isWeekend(in: calendar) {
        weekends.insert(time)
      } else {
        others.insert(time)
      }
    }
    guard weekends.count == 1, others.count == 1, let end = weekends.first, let week = others.first
    else { return nil }
    return end == week ? .everyDay(week) : .weekends(end, others: week)
  }
}
