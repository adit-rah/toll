import Foundation
import Promises

/// When one thing in the calendar starts and ends. There is nowhere to put what it is, who is in it
/// or where, so none of that can be kept.
public struct EventTime: Equatable, Sendable {
  public let start: Date
  public let end: Date
  public let allDay: Bool

  public init(start: Date, end: Date, allDay: Bool = false) {
    self.start = start
    self.end = end
    self.allDay = allDay
  }
}

/// The two times a night can change for: when the evening's last thing ends and when the next
/// morning's first one starts.
public struct EventTimes: Equatable, Sendable {
  public let lastEnd: Date?
  public let firstStart: Date?

  public init(lastEnd: Date?, firstStart: Date?) {
    self.lastEnd = lastEnd
    self.firstStart = firstStart
  }

  /// Where one day's things end and the next day's begin, and how long a thing may be before it
  /// says nothing about when someone is busy.
  static let morningFrom = TimeOfDay(3)
  static let longestHours = 16

  /// What to ask the calendar for: from this night's noon to the end of the next day.
  public static func asked(at now: Date, in calendar: Calendar) -> DateInterval? {
    let night = Night(containing: now, in: calendar)
    guard let from = night.date(at: TimeOfDay(12), in: calendar),
      let to = night.adding(1, in: calendar).date(at: morningFrom, in: calendar)
    else { return nil }
    return DateInterval(start: from, end: max(from, to))
  }

  public init(of events: [EventTime], at now: Date, in calendar: Calendar) {
    let night = Night(containing: now, in: calendar)
    let timed = events.filter {
      !$0.allDay && $0.end > $0.start
        && $0.end.timeIntervalSince($0.start) < Double(Self.longestHours * 3600)
    }
    guard let noon = night.date(at: TimeOfDay(12), in: calendar),
      let morning = night.date(at: Self.morningFrom, in: calendar),
      let after = night.adding(1, in: calendar).date(at: Self.morningFrom, in: calendar)
    else {
      self.init(lastEnd: nil, firstStart: nil)
      return
    }
    self.init(
      lastEnd: timed.filter { $0.start >= noon && $0.start < morning }.map(\.end).max(),
      firstStart: timed.filter { $0.start >= morning && $0.start < after }.map(\.start).min())
  }
}
