import Foundation

extension WeeklySchedule {
  /// The lock's hours: each rule's start moved `minutes` earlier, wake unchanged (D76). A start
  /// moved back past midnight starts the day before. Never longer than a day can hold.
  public func locking(_ minutes: Int) -> WeeklySchedule {
    locking(before: minutes, after: 0)
  }

  /// The lock's hours around sleep (#144): each rule's start moved `before` earlier and its end
  /// `after` later. A start moved back past midnight starts the day before. Never longer than a day
  /// can hold: the before side keeps its room first.
  public func locking(before: Int, after: Int) -> WeeklySchedule {
    guard before > 0 || after > 0 else { return self }
    return WeeklySchedule(
      rules: rules.map { rule in
        let room = max(0, 1440 - TimeWindow.minimumMinutes - rule.window.minutes)
        let lead = max(0, min(before, room))
        let trail = max(0, min(after, room - lead))
        let start = rule.window.start.adding(minutes: -lead)
        let days =
          start.minuteOfDay > rule.window.start.minuteOfDay
          ? Set(rule.days.map(\.previous)) : rule.days
        return Rule(
          days: days,
          window: TimeWindow(start: start, end: rule.window.end.adding(minutes: trail)))
      })
  }
}
