import Foundation
import Pages
import Promises

/// The usual times as the two groups people think in: school nights, and Friday and Saturday.
extension LockSettings {
  enum Group: Hashable {
    case weeknights, weekend

    var days: [Int] { self == .weekend ? [6, 7] : [1, 2, 3, 4, 5] }
  }

  static func hours(_ group: Group, _ usual: UsualHours?) -> UsualHours.Hours? {
    group.days.compactMap { usual?.byWeekday[$0] }.first
  }

  /// What the page shows: the saved times, the plan's, or a plain night.
  static func draft(_ group: Group, _ state: State, _ now: Snapshot) -> UsualHours.Hours {
    state.drafts[group] ?? hours(group, now.usual) ?? hours(.weeknights, now.usual)
      ?? .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0))
  }

  static func plannedLock(_ now: Snapshot) -> TimeOfDay? {
    guard let line = now.plan?.lines.first(where: { $0.kind == .lock }),
      case .beforeSleep = line.reason
    else { return nil }
    return line.time
  }

  static func length(_ hours: UsualHours.Hours) -> Int {
    (hours.unlock.minutes - hours.lock.minutes + 1440) % 1440
  }

  static func startsInDay(_ time: TimeOfDay) -> Bool { Numbers.dayLockHours.contains(time.hour) }

  /// Both groups change together while they're the same.
  static func changed(_ group: Group, to hours: UsualHours.Hours, _ usual: UsualHours?)
    -> UsualHours
  {
    guard var usual else { return UsualHours(every: hours) }
    let together =
      group == .weeknights
      && Self.hours(.weekend, usual) == Self.hours(.weeknights, usual)
    let days = together ? Array(1...7) : group.days
    for day in days where usual.byWeekday[day] != nil || group == .weekend {
      usual.byWeekday[day] = hours
    }
    return usual
  }

  static func save(_ group: Group, _ hours: UsualHours.Hours, _ now: Snapshot) -> [PageStep] {
    [.send(.lock(.setUsual(changed(group, to: hours, now.usual))))]
  }

  static func saveTimes(_ group: Group, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let new = draft(group, state, now)
    guard (Numbers.shortestLockMinutes...Numbers.longestLockMinutes).contains(length(new))
    else { return [] }
    let was = hours(group, now.usual).map { startsInDay($0.lock) } ?? false
    if startsInDay(new.lock), !was {
      state.asking = group
      return [.go(.sleepDayTimes)]
    }
    state.drafts[group] = nil
    return save(group, new, now) + [.back]
  }
}
