import Foundation

/// The night's rules are stored as every block's are: the calendar days each window starts on
/// (D29), which reconcile, DeviceActivity's file and every wake read. A person thinks in nights
/// instead: Thursday night is Thursday's, even when they fall asleep at 12:30 am on Friday. So the
/// night is chosen and shown by the evening it begins on, and filed by the day its sleep starts
/// (D151).
extension TimeWindow {
  /// Sleep from midnight to noon begins the evening before, as a night's key does (D140): bed at
  /// 12:30 am on Friday is Thursday night. From noon, it's that day's evening.
  public var bedAfterMidnight: Bool { start.minuteOfDay < 12 * 60 }

  /// A night ends the day after its evening: it crosses midnight, or its bed is already past it.
  public var endsNextDay: Bool { crossesMidnight || bedAfterMidnight }
}

extension WeeklySchedule.Rule {
  /// A night's rule from the evenings its nights begin on: a bed after midnight starts on the day
  /// after each.
  public init(nights: Set<Weekday>, window: TimeWindow) {
    self.init(
      days: window.bedAfterMidnight ? Set(nights.map(\.next)) : nights, window: window)
  }

  /// The evenings this rule's nights begin on, read as a night's rule.
  public var nights: Set<Weekday> {
    window.bedAfterMidnight ? Set(days.map(\.previous)) : days
  }

  /// The same nights at other hours: a bed moved across midnight moves the days it's filed on,
  /// not the nights.
  public func night(_ window: TimeWindow) -> WeeklySchedule.Rule {
    WeeklySchedule.Rule(nights: nights, window: window)
  }
}

extension WeeklySchedule {
  /// The night's hours as setup, Settings › Sleep and Health choose them: every night, or Sunday
  /// to Thursday nights apart from Friday and Saturday nights ("Different on weekends").
  public static func nights(_ window: TimeWindow, weekends: TimeWindow?) -> WeeklySchedule {
    guard let weekends else { return .everyDay(window) }
    return WeeklySchedule(rules: [
      Rule(nights: Weekday.schoolNights, window: window),
      Rule(nights: Weekday.weekendNights, window: weekends),
    ])
  }

  /// The weeknights' hours, read back by their evenings: the first rule with a school night.
  public var weeknights: TimeWindow? {
    rules.first { !$0.nights.isDisjoint(with: Weekday.schoolNights) }?.window
  }

  /// Friday and Saturday nights' own hours, when the night is the two rules "Different on
  /// weekends" makes.
  public var weekends: TimeWindow? {
    guard rules.count == 2 else { return nil }
    return rules.first { $0.nights == Weekday.weekendNights }?.window
  }

  /// Every evening any rule's nights begin on.
  public var nights: Set<Weekday> {
    rules.reduce(into: Set<Weekday>()) { $0.formUnion($1.nights) }
  }

  /// A rule whose days differ from its nights: an older build, which takes days for nights, would
  /// read and write it wrong.
  public var hasRefiledNight: Bool {
    rules.contains { $0.days != Weekday.all && $0.window.bedAfterMidnight }
  }
}

extension Weekday {
  var previous: Weekday { Weekday(rawValue: (rawValue + 5) % 7 + 1) ?? .sunday }
}
