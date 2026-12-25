import Foundation
import Promises

/// A stretch with no events, between two that are there. After the day's last event there's nothing to
/// say "until".
public struct Gap: Sendable, Equatable {
  public let start: Date
  public let end: Date

  /// Nobody is offered one in these.
  static let notOffered: Situation = [
    .justTheLock, .newBaby, .hardTime, .ill, .away, .shifts, .somethingBig,
  ]

  /// The one they're in now, when it's worth a few minutes away. At most one a day.
  public static func offered(_ now: Snapshot) -> Gap? {
    guard let day = now.own.day, day.work != nil, now.allowed[.calendar] == true,
      !now.lock.isNight, !now.lock.isLocked, now.situation.isDisjoint(with: notOffered),
      day.kept.answered != date(now.now, in: now.calendar), day.kept.timer(at: now.now) == nil,
      Numbers.gapHours.contains(now.calendar.component(.hour, from: now.now)),
      let gap = around(now.now, day.busy, in: now.calendar)
    else { return nil }
    return gap
  }

  static func around(_ now: Date, _ busy: [DateInterval], in calendar: Calendar) -> Gap? {
    let today = calendar.dateInterval(of: .day, for: now)
    let events = joined(busy).filter { today?.intersects($0) == true }
    guard !events.contains(where: { $0.start <= now && now < $0.end }),
      let before = events.last(where: { $0.end <= now })?.end,
      let next = events.first(where: { $0.start > now })?.start,
      today?.contains(next) == true, today?.contains(before) == true,
      next.timeIntervalSince(before) >= Double(Numbers.shortestGap) * 60,
      next.timeIntervalSince(now) >= Double(Numbers.leftOfGap) * 60
    else { return nil }
    return Gap(start: before, end: next)
  }
}

/// In order, with those that touch or overlap made one, so no minute counts twice.
func joined(_ busy: [DateInterval]) -> [DateInterval] {
  busy.filter { $0.duration > 0 }.sorted { $0.start < $1.start }.reduce(into: []) { all, next in
    if let last = all.last, next.start <= last.end {
      all[all.count - 1] = DateInterval(start: last.start, end: max(last.end, next.end))
    } else {
      all.append(next)
    }
  }
}
