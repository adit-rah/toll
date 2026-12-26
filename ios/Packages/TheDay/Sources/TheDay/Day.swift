import Foundation
import Promises

/// One of the person's calendars, by the name they gave it.
public struct NamedCalendar: Codable, Sendable, Equatable, Identifiable {
  public let id: String
  public let name: String

  public init(id: String, name: String) {
    self.id = id
    self.name = name
  }
}

/// Which one is work.
public enum Picked: Codable, Sendable, Equatable {
  case calendar(String)
  /// "None of these", or "Not now". It's asked once.
  case none
}

public enum DayCommand: Codable, Sendable, Equatable {
  public static let part = "day"

  case pick(Picked)
  /// "Not now" to a gap: nothing more about gaps today.
  case notNow
  case startTimer
  case endTimer
  /// They've looked at where the day went.
  case looked
  /// As if it was never asked which calendar is work. A timer that runs still rings.
  case forget
}

/// What's kept from day to day. No event is ever in it.
public struct DayKept: Codable, Sendable, Equatable {
  /// Nil until it's been asked.
  public private(set) var picked: Picked?
  /// The last day a gap was answered, either way.
  public private(set) var answered: Night?
  public private(set) var looked: Night?
  public private(set) var timer: DateInterval?

  public init() {}

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    picked = try from.decodeIfPresent(Picked.self, forKey: .picked)
    answered = try from.decodeIfPresent(Night.self, forKey: .answered)
    looked = try from.decodeIfPresent(Night.self, forKey: .looked)
    timer = try from.decodeIfPresent(DateInterval.self, forKey: .timer)
  }

  public mutating func carryOut(_ command: DayCommand, at now: Date, in calendar: Calendar) {
    let today = date(now, in: calendar)
    switch command {
    case .pick(let picked): self.picked = picked
    case .notNow: answered = today
    case .startTimer:
      answered = today
      timer = DateInterval(start: now, duration: Double(Numbers.away) * 60)
    case .endTimer: timer = nil
    case .looked: looked = today
    case .forget:
      let timer = timer
      self = DayKept()
      self.timer = timer
    }
  }

  /// Until when it runs, while it does.
  public func timer(at now: Date) -> Date? {
    timer.flatMap { $0.start <= now && now < $0.end ? $0.end : nil }
  }
}

/// The date itself. An event belongs to its date, not to a night.
func date(_ now: Date, in calendar: Calendar) -> Night {
  Night(containing: now, in: calendar).day(of: now, in: calendar)
}

extension Night {
  /// Before noon a moment is still in the night before, and its date is the next one.
  fileprivate func day(of now: Date, in calendar: Calendar) -> Night {
    calendar.component(.hour, from: now) < 12 ? adding(1, in: calendar) : self
  }
}

/// What the pages are given.
public struct DayNow: Codable, Sendable, Equatable {
  public var kept: DayKept
  /// Empty until iPhone allows it.
  public var calendars: [NamedCalendar]
  /// Today, in the calendar they picked and no other. All-day events aren't in it.
  public var busy: [DateInterval]

  public init(
    kept: DayKept = DayKept(), calendars: [NamedCalendar] = [], busy: [DateInterval] = []
  ) {
    self.kept = kept
    self.calendars = calendars
    self.busy = busy
  }

  /// The one that's work, if it's still on the phone.
  public var work: NamedCalendar? {
    guard case .calendar(let id) = kept.picked else { return nil }
    return calendars.first { $0.id == id }
  }
}

extension OwnKey where Value == DayNow {
  static var day: Self { .init("day") }
}

extension OwnState {
  /// Nil until whoever keeps it has read it.
  public var day: DayNow? {
    get { self[.day] }
    set { self[.day] = newValue }
  }
}
